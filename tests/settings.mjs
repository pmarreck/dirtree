import assert from 'node:assert/strict'
import {mkdtempSync, mkdirSync, readFileSync, writeFileSync, existsSync, renameSync} from 'node:fs'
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
assert.deepEqual(JSON.parse(read()).annotate.map(e => e.path), ['a','sub/a.tmp'])
assert.equal(JSON.parse(read()).annotate[1].description, '')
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
for (const bad of ['{', '{"version":2}', '{"version":1,"depth":2,"de\\u0070th":3}',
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
assert.deepEqual(JSON.parse(readFileSync(large+'/.dirtree-state.pb.json')).annotate, notes)
console.log('PB JSON migration, inheritance, rollback and rejection checks passed')
