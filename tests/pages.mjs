import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {stripVTControlCharacters as plain} from 'node:util'
import {runInNewContext} from 'node:vm'

const html = readFileSync(process.argv[2], 'utf8')
const readme = readFileSync(process.argv[3], 'utf8')
const data = html.match(/<script type="application\/json" id="views">([^<]+)<\/script>/)
assert.ok(data, 'Missing native tree captures for the interactive README')
const views = JSON.parse(data[1])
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
const source = html.match(/<script id="model">([^]*?)<\/script>/)[1]
const {parse,annotate} = runInNewContext(source + '\n;({parse,annotate})')
assert.equal(parse('dirtree --help').help,true)
assert.equal(parse('-h').help,true)
assert.equal(parse('--hide .git build').key, '--hide .git --hide build')
assert.equal(parse('dirtree --depth=3 --open .git').key,'--depth 3 --open .git')
assert.equal(parse("dirtree note README.md 'The README'").note,'The README')
assert.equal(parse('annotate README.md ""').note,'')
assert.equal(parse('dirtree hide .git build').save,'--hide')
assert.equal(parse('open .git build').save,'--open')
assert.equal(parse('close .git build').save,'--close')
assert.equal(parse('show .git build').save,'--show')
for (const bad of ['--depth 0','--depth 5','--depth 1 --depth 2','--hide unknown','note README.md','note README.md "unfinished','; echo unsafe','note README.md "x\x1b[2J"']) {
  assert.throws(() => parse(bad),bad)
}
const notes = new Map([['README.md','The README'],['tests/orbit.zig','Test suite']])
const hidden = parse('hide .git build')
assert.equal(parse('--show .git',hidden).key, '--hide build')
assert.equal(parse('',hidden).key, '--hide .git --hide build')
assert.equal(parse('--show .git --open .git',hidden).key, '--open .git --hide build')
for (const [key,view] of Object.entries(views)) {
  assert.equal(parse('dirtree ' + key).key,key)
  const output = annotate(view,notes,key)
  assert.equal(output === plain(output),key.includes('--no-color'),key)
  assert.equal(/README\.md +# The README/.test(plain(output)), !key.includes('--no-notes'), key)
  assert.equal(plain(output).includes('Test suite'), !key.includes('--no-notes') && !key.includes('--depth 1'),key)
  assert.equal(plain(output).includes('Orbital mechanics'),view.includes('Orbital mechanics'),key)
}
// Sweep exact lookups per entry, not elapsed time. A second traversal or
// comparing every row to every saved note exceeds the budget.
for (const n of [8,16,32,64]) {
  let lookups = 0
  const lines = Array.from({length:n},(_,i) => '├── file' + i)
  const probe = {size:n, get(path) { ++lookups; return path }}
  const output = annotate(['~/orbit/', ...lines].join('\n'),probe,'--no-color')
  assert.equal(lookups,n)
  assert.deepEqual(plain(output).split('\n').slice(1).map(line => line.split('# ')[1]), lines.map((_,i) => 'file'+i))
}
console.log('Verified all 288 native views, note overlays, command parsing, static tree and attribution')
