import {mkdirSync, writeFileSync, readFileSync, realpathSync} from 'node:fs'
import {spawnSync} from 'node:child_process'
import assert from 'node:assert/strict'

// The only filesystem the example reads is created under the Nix build directory.
const root = realpathSync('.') + '/'
const cwd = root + 'orbit'
for (const dir of ['assets', 'build/cache', 'src', 'tests']) {
  mkdirSync(cwd + '/' + dir, {recursive: true})
}
for (const path of ['README.md', 'build.zig', 'assets/earth.png', 'assets/moon.png',
  'build/cache/orbit.o', 'build/orbit', 'src/main.zig', 'src/orbit.zig', 'tests/orbit.zig']) {
  writeFileSync(cwd + '/' + path, '')
}

// @big_o {"function":"orbit.run","id":"capture_orbit","n":"output bytes for fixed orbit tree","work":"bytes copied","model":"O(n)"}
function run(args) {
  const result = spawnSync('dirtree', args, {cwd, encoding: 'utf8', timeout: 15000,
    env: {...process.env, LANG: 'C', DIRTREE_AUTO_SIMPLE: '0'}})
  assert.equal(result.status, 0, result.error?.message ?? result.stderr)
  return result.stdout.trimEnd().replace(root, '~/')
}

// @big_o {"function":"orbit.capture","id":"orbit_matrix","n":"commands of bounded length","work":"native invocations","model":"O(n)"}
export function capture(commands) {
  const [close, note, list] = commands.split('\n')
  assert.equal(close, 'dirtree close build')
  run(close.split(' ').slice(1))
  const [,path,description] = note.match(/^dirtree annotate (\S+) "([^"]+)"$/)
  run(['annotate', path, description])
  const args = list.split(' ').slice(1)
  const before = readFileSync(cwd + '/.dirtree-state', 'utf8')
  const views = {}
  for (const depth of ['', '--depth 1', '--depth 2'])
    for (const build of ['', '--open build'])
      for (const assets of ['', '--hide assets'])
        for (const notes of ['', '--no-notes'])
          for (const color of ['', '--no-color']) {
            const key = [depth, build, assets, notes, color].filter(Boolean).join(' ')
            views[key] = run(args.concat(key ? key.split(' ') : []))
          }
  assert.equal(readFileSync(cwd + '/.dirtree-state', 'utf8'), before)
  return views
}
