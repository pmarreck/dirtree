import assert from 'node:assert/strict'
import {mkdtempSync, mkdirSync, readFileSync, writeFileSync, existsSync, renameSync, symlinkSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {spawnSync} from 'node:child_process'

const dir = mkdtempSync(tmpdir() + '/dirtree-settings-')
const legacy = dir + '/.dirtree-state'
const file = legacy + '.pb.json'
const original = 'ver=1.2\ndepth=2\ncolor=false\nhide=[\n\tsub/*.tmp\n]\nannotate=[\n\ta = old\n]\nextra=keep\n'
writeFileSync(legacy,original)
mkdirSync(dir+'/sub')
writeFileSync(dir+'/a','')
writeFileSync(dir+'/sub/a.tmp','')
function run(args, status=0, cwd=dir) {
  const r = spawnSync(process.env.DIRTREE_BIN,args,{cwd,encoding:'utf8',
    env:{HOME:dir,PATH:'',DIRTREE_LANG:'en',XDG_CACHE_HOME:dir}})
  assert.equal(r.status,status, r.error?.message || r.stderr)
  return r
}
const read = () => readFileSync(file,'utf8')
assert.match(run(['--simple']).stdout, /# old/)
assert.ok(!existsSync(file))
run(['rewrite-settings'])
assert.ok(existsSync(file),'rewrite-settings should migrate .dirtree-state to .dirtree-state.pb.json')
assert.equal(readFileSync(legacy,'utf8'),original)
const migrated = read()
assert.deepEqual(JSON.parse(migrated).annotate,{a:'old'})
assert.equal(JSON.parse(migrated).version,2)
assert.equal(JSON.parse(migrated).depth,2)
assert.equal(JSON.parse(migrated).color,false)
assert.match(migrated,/extra=keep/)
run(['rewrite-settings'])
assert.equal(read(),migrated)
run(['note','a','C:\\temp "¶" 雪'])
assert.ok(read().includes('C:⧷temp ˮ\uF000¶ˮ 雪'))
assert.match(run(['--simple']).stdout,/C:\\temp "¶" 雪/)
assert.doesNotMatch(run(['--simple']).stdout,/a\.tmp/)
assert.match(run(['--simple','--show-hidden']).stdout,/a\.tmp/)
run(['note','sub/a.tmp',''])
run(['note','gone','orphan'])
run(['purge-orphaned-notes'])
assert.deepEqual(Object.keys(JSON.parse(read()).annotate), ['a','sub/a.tmp'])
assert.equal(JSON.parse(read()).annotate['sub/a.tmp'], '')
const saved = read()
assert.equal(spawnSync(process.env.DIRTREE_BIN,['depth','4'],{
  cwd:dir, env:{HOME:dir,PATH:'',DIRTREE_STATE_FORMAT:'legacy'}
}).status, 1)
assert.equal(read(),saved)
run(['depth','1'])
assert.match(run(['--simple'],0,dir+'/sub').stderr,/\.dirtree-state\.pb\.json: depth=1/)
assert.doesNotMatch(run(['--simple']).stdout,/\.dirtree-state|a\.tmp/)
assert.equal(readFileSync(legacy,'utf8'),original)
renameSync(file,file+'.saved')
assert.match(run(['--simple']).stdout, /# old/)
for (const bad of ['{', '{"version":2}', '{"version":3}', '{"version":1,"depth":2,"de\\u0070th":3}',
 '{"version":2,"annotate":[]}', '{"version":1,"annotate":{}}',
 '{"version":2,"annotate":{"bad\\uf000":"x"}}',
 '{"version":2,"annotate":{"a":false}}', '{"version":2,"annotate":{"a":"¶"}}',
 '{"version":2,"annotate":{"a":"x","\\u0061":"y"}}',
 '{"version":1,"annotate":[{"path":"a","description":"x"},{"path":"a","description":"y"}]}',
 '{"version":1,"passthrough":["\\uf000"]}', '{"version":1,"future":true}']) {
  writeFileSync(file,bad)
  assert.match(run(['depth','3'],1).stderr,/\.pb\.json/)
  assert.equal(read(),bad)
}
renameSync(file,file+'.invalid')
const large = dir+'/large'
mkdirSync(large)
const notes = Array.from({length:227}, (_,i)=>({path:'file-'+(i+100),description:'note = '+i}))
writeFileSync(large+'/.dirtree-state','ver=1.2\nannotate=[\n'+
  notes.map(n=>'\t'+n.path+' = '+n.description+'\n').join('')+']\n')
run(['depth','3'],0,large)
run(['rewrite-settings'],0,large)
assert.deepEqual(JSON.parse(readFileSync(large+'/.dirtree-state.pb.json')).annotate,
  Object.fromEntries(notes.map(n=>[n.path,n.description])))
const parentState = readFileSync(large+'/.dirtree-state.pb.json','utf8')
mkdirSync(large+'/child')
run(['depth','2'],0,large+'/child')
assert.equal(readFileSync(large+'/.dirtree-state.pb.json','utf8'),parentState)
assert.deepEqual(JSON.parse(readFileSync(large+'/child/.dirtree-state.pb.json')).annotate,{})

const special = 'C:\\a"¶\uF000雪'
const key = 'C:⧷aˮ\uF000¶\uF000\uF000雪'
const v1 = JSON.stringify({version:1,annotate:[{path:key,description:'old ˮnoteˮ'},{path:'a',description:''}]})
writeFileSync(file,v1)
writeFileSync(dir+'/'+special,'')
assert.ok(run(['--simple']).stdout.includes('old "note"'))
assert.equal(read(),v1)
run(['depth','4'],0,dir+'/sub')
assert.equal(read(),v1)
assert.ok(!existsSync(file+'.v1.bak'))
run(['depth','2'])
assert.equal(readFileSync(file+'.v1.bak','utf8'),v1)
assert.doesNotMatch(run(['--simple']).stdout,/\.v1\.bak/)
assert.deepEqual(JSON.parse(read()).annotate,{[key]:'old ˮnoteˮ',a:''})
run(['note',special,'a\\b "c"'])
assert.deepEqual(JSON.parse(read()).annotate,{[key]:'a⧷b ˮcˮ',a:''})
assert.ok(run(['--simple']).stdout.includes('a\\b "c"'))
const v2 = read()
run(['rewrite-settings'])
assert.equal(read(),v2)
const downgrade = spawnSync(process.env.DIRTREE_BIN,['rewrite-settings'],{
  cwd:dir,env:{HOME:dir,PATH:'',DIRTREE_STATE_FORMAT:'v1'},encoding:'utf8'})
assert.equal(downgrade.status,0,downgrade.stderr)
assert.deepEqual(JSON.parse(read()).annotate,[{path:key,description:'a⧷b ˮcˮ'},{path:'a',description:''}])
assert.equal(JSON.parse(read()).version,1)
const changed = read()
assert.equal(run(['rewrite-settings'],1).status,1)
assert.equal(read(),changed)
assert.equal(readFileSync(file+'.v1.bak','utf8'),v1)
const linked = dir+'/linked'
mkdirSync(linked)
const originalFile = linked+'/.dirtree-state.pb.json'
writeFileSync(originalFile,v1)
symlinkSync(originalFile,originalFile+'.v1.bak')
run(['rewrite-settings'],1,linked)
assert.equal(readFileSync(originalFile,'utf8'),v1)

// Every non-NUL control character is legal inside a Unix filename. Exercise
// those and their literal PB lookalikes together, including the escape marker.
const glyphs = '·¯«»ϟ¿¡ª⌫⇥¶↧§⏎ȯʘƔ¹²º³µɨ⏹©¦Ƶ⎋Ξǁǀ¬ˮ⧷'
const controls = Array.from({length:31},(_,i)=>String.fromCharCode(i+1)).join('')
const marker = '\uF000'
const name = 'x'+controls+'"\\'+glyphs+marker+'x'
const encoded = 'x'+glyphs.slice(1)+Array.from(glyphs+marker,g=>marker+g).join('')+'x'
const chars = dir+'/characters'
mkdirSync(chars)
writeFileSync(chars+'/'+name,'')
run(['note',name,'all glyphs'],0,chars)
const charsFile = chars+'/.dirtree-state.pb.json'
const written = readFileSync(charsFile,'utf8')
assert.deepEqual(JSON.parse(written).annotate,{[encoded]:'all glyphs'})
run(['rewrite-settings'],0,chars)
assert.equal(readFileSync(charsFile,'utf8'),written)
assert.match(run(['--simple'],0,chars).stdout,/# all glyphs/)
console.log('PB JSON migration, inheritance, rollback and rejection checks passed')
