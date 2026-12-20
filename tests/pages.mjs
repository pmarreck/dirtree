import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {stripVTControlCharacters as plain} from 'node:util'

const html = readFileSync(process.argv[2], 'utf8')
const readme = readFileSync(process.argv[3], 'utf8')
const data = html.match(/<script type="application\/json" id="views">([^<]+)<\/script>/)
assert.ok(data, 'Missing native tree captures for the interactive README')
const views = JSON.parse(data[1])
assert.equal(Object.keys(views).length, 48)
const example = readme.split('```sh\n')[1].split('\n```')[0]
assert.ok(html.includes(example))
assert.ok(html.includes(readme.split('**')[1]))
const initial = `~/orbit/
├── README.md
├── assets/
│   ├── earth.png
│   └── moon.png
├── build/*
├── build.zig
├── src/
│   ├── main.zig
│   └── orbit.zig # Orbital mechanics
└── tests/
    └── orbit.zig`
assert.ok(html.includes(initial), 'Missing readable initial tree without scripts')
assert.equal(plain(views['']), initial)
assert.doesNotMatch(html, /\/nix\/store\/|\/home\/|\/Users\/|\/build\/orbit\/|@@[A-Z]+@@|@font-face/)
assert.match(html, /Copyright \(c\) 2025 Coder/)
assert.match(html, /Copyright \(c\) 2024 Mitchell Hashimoto, Ghostty contributors/)
for (const depth of [1, 2, 3]) {
  for (let bits = 0; bits < 16; ++bits) {
    const [open, hide, notesOff, mono] = [1,2,4,8].map(bit => Boolean(bits & bit))
    const key = [depth === 3 ? '' : '--depth ' + depth, open && '--open build',
      hide && '--hide assets', notesOff && '--no-notes', mono && '--no-color'].filter(Boolean).join(' ')
    const output = views[key]
    assert.ok(output, 'Missing ' + key)
    const tree = plain(output)
    assert.equal(output === tree, mono, key)
    assert.equal(tree.includes('assets/'), !hide, key)
    assert.equal(tree.includes('earth.png'), !hide && depth > 1, key)
    assert.equal(tree.includes('build/*'), !open || depth === 1, key)
    assert.equal(tree.includes('cache/'), open && depth > 1, key)
    assert.equal(tree.includes('orbit.o'), open && depth === 3, key)
    assert.equal(tree.includes('Orbital mechanics'), !notesOff && depth > 1, key)
    assert.ok(tree.endsWith(depth === 1 ? '└── tests/*' : '    └── orbit.zig'), key)
  }
}
console.log('Verified all 48 CLI views, static tree, shared example and attribution')
