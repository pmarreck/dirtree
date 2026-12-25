import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {stripVTControlCharacters as plain} from 'node:util'
import {runInNewContext} from 'node:vm'

const html = readFileSync(process.argv[2], 'utf8')
assert.ok(html.includes('href="https://github.com/mbadolato/iTerm2-Color-Schemes/blob/master/ghostty/Cobalt2"'), 'Missing terminal theme credit')
const readme = readFileSync(process.argv[3], 'utf8')
const {views,help,novel,error} = JSON.parse(readFileSync('oracle.json','utf8'))
const fixture = JSON.parse(html.match(/id="fixture">([^<]+)</)[1])
const source = html.match(/<script id="host">([^]*?)<\/script>/)[1]
const invoke = runInNewContext(source + '\n;invoke',{WebAssembly,TextEncoder,TextDecoder})
const wasm = new WebAssembly.Module(Buffer.from(html.match(/id="engine">([^<]+)</)[1],'base64'))
const run = (args,saved=fixture.saved) => invoke(wasm,fixture.files,saved,args)
assert.equal(run(['--hide','missions','--close','src']).ansi,novel)
assert.equal(run(['--help']).ansi,help)
assert.equal(run(['--unknown-option']).stderr,error)
assert.equal(run(['--unknown-option']).code,1)
assert.equal(run(['-h']).ansi,help)
assert.equal(run(['--hide','.git','build']).ansi,views['--hide .git --hide build'])
assert.equal(run(['--depth=3','--open','.git']).ansi,views['--depth 3 --open .git'])
assert.equal(run(['note','README.md']).kind,'failure')
for (const args of [['--hide','unknown'],[';','echo','unsafe'],['tui'],['--sort','modified']])
  assert.equal(run(args).kind,'failure',args.join(' '))
assert.notEqual(views['--depth 2'], views['--depth 3'], 'depth 3 needs a branch outside build')
assert.match(plain(views['--depth 3']), /kepler\.zig/)
assert.match(html,/Usage: dirtree \[OPTIONS\] \[PATH\]/)
assert.equal(Object.keys(views).length, 288)
const example = readme.split('```sh\n')[1].split('\n```')[0]
assert.ok(html.includes(example))
assert.ok(html.includes(readme.split('**')[1]))
const initial = `~/orbit/
├── .git/*
├── README.md
├── assets/
│   ├── earth.png
│   ├── moon.png
│   └── textures/
│       ├── cloud-map.png
│       └── stars.png
├── build/*
├── build.zig
├── missions/
│   ├── apollo/
│   │   ├── launch.json
│   │   └── tracks/
│   │       └── coast.csv
│   └── voyager/
│       └── flyby.json
├── src/
│   ├── main.zig
│   ├── orbit.zig # Orbital mechanics
│   ├── physics/
│   │   ├── integrators/
│   │   │   ├── euler.zig
│   │   │   └── rk4.zig
│   │   └── kepler.zig
│   └── render/
│       ├── camera.zig
│       └── sky.zig
└── tests/
    ├── fixtures/
    │   ├── circular.csv
    │   └── escape.csv
    └── orbit.zig`
assert.ok(html.includes(initial), 'Missing readable initial tree without scripts')
assert.equal(plain(views['']), initial)
assert.doesNotMatch(html, /\/nix\/store\/|\/home\/|\/Users\/|\/build\/orbit\/|@@[A-Z]+@@|@font-face/)
assert.match(html, /Copyright \(c\) 2025 Coder/)
assert.match(html, /Copyright \(c\) 2024 Mitchell Hashimoto, Ghostty contributors/)
for (const depth of [1, 2, 3, 4]) {
 for (const git of ['', '--open .git', '--hide .git']) {
  for (const build of ['', '--open build', '--hide build']) {
   for (let bits = 0; bits < 8; ++bits) {
    const [hide, notesOff, mono] = [1,2,4].map(bit => Boolean(bits & bit))
    const open = build === '--open build'
    const key = [depth === 4 ? '' : '--depth ' + depth, git, build,
      hide && '--hide assets', notesOff && '--no-notes', mono && '--no-color'].filter(Boolean).join(' ')
    const output = views[key]
    assert.ok(output, 'Missing ' + key)
    const tree = plain(output)
    assert.equal(output === tree, mono, key)
    assert.equal(tree.includes('assets/'), !hide, key)
    assert.equal(tree.includes('earth.png'), !hide && depth > 1, key)
    assert.equal(tree.includes('build/'), build !== '--hide build', key)
    assert.equal(tree.includes('build/*'), build !== '--hide build' && (!open || depth === 1), key)
    assert.equal(tree.includes('.git/'), git !== '--hide .git', key)
    assert.equal(tree.includes('HEAD'), git === '--open .git' && depth > 1, key)
    assert.equal(tree.includes('cache/'), open && depth > 1, key)
    assert.equal(tree.includes('orbit.o'), open && depth >= 3, key)
    assert.equal(tree.includes('kepler.zig'), depth >= 3, key)
    assert.equal(tree.includes('rk4.zig'), depth === 4, key)
    assert.equal(tree.includes('Orbital mechanics'), !notesOff && depth > 1, key)
    assert.ok(tree.endsWith(depth === 1 ? '└── tests/*' : '    └── orbit.zig'), key)
   }
  }
 }
}
const hidden = run(['hide','.git','build']).saved
assert.equal(run(['--show','.git'],hidden).ansi,views['--hide build'])
assert.equal(run([],hidden).ansi,views['--hide .git --hide build'])
assert.equal(run(['--show','.git','--open','.git'],hidden).ansi,views['--open .git --hide build'])
for (const verb of ['open','close','show','hide'])
  assert.equal(run([verb,'.git','build']).kind,'saved')
const noted = run(['note','README.md','The README']).saved
assert.equal(JSON.parse(noted).annotate['README.md'],'The README')
const both = run(['annotate','tests/orbit.zig','Test suite'],noted).saved
assert.equal(run(['annotate','README.md',''],noted).stdout,initial)
for (const [key,view] of Object.entries(views)) {
  const args = key ? key.split(' ') : []
  assert.equal(run(args).ansi,view,key)
  const output = run(args,both).ansi
  assert.equal(output === plain(output),key.includes('--no-color'),key)
  assert.equal(/README\.md +# The README/.test(plain(output)), !key.includes('--no-notes'), key)
  assert.equal(plain(output).includes('Test suite'), !key.includes('--no-notes') && !key.includes('--depth 1'),key)
  assert.equal(plain(output).includes('Orbital mechanics'),view.includes('Orbital mechanics'),key)
}
// Sweep exact lookups per entry, not elapsed time. A second traversal or
// comparing every row to every saved note exceeds the budget.
for (const n of [8,16,32,64]) {
  const files = Array.from({length:n},(_,i) => 'file'+String(i).padStart(2,'0'))
  const saved = JSON.stringify({...JSON.parse(fixture.saved),
    annotate:Object.fromEntries(files.map(path=>[path,path]))})
  const {stdout,probes} = invoke(wasm,files,saved,['--no-color'])
  assert.equal(probes,n)
  assert.deepEqual(stdout.split('\n').slice(1).map(line => line.split('# ')[1]), files)
}
console.log('Verified 288 native/WASM pairs, help, dynamic paths, notes, scaling, static tree and attribution')
