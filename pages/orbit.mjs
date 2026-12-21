import {mkdirSync, writeFileSync, readFileSync, realpathSync} from 'node:fs'
import {dirname} from 'node:path'
import {spawnSync} from 'node:child_process'
import assert from 'node:assert/strict'

// The only filesystem the example reads is created under the Nix build directory.
const root = realpathSync('.') + '/'
const cwd = root + 'orbit'
const files = [
  '.git/HEAD', '.git/config', '.git/objects/3a/9d28', '.git/refs/heads/main',
  'README.md', 'build.zig', 'assets/earth.png', 'assets/moon.png',
  'assets/textures/cloud-map.png', 'assets/textures/stars.png',
  'build/cache/orbit.o', 'build/orbit', 'build/release/bin/orbit',
  'missions/apollo/launch.json', 'missions/apollo/tracks/coast.csv', 'missions/voyager/flyby.json',
  'src/main.zig', 'src/orbit.zig', 'src/physics/kepler.zig',
  'src/physics/integrators/euler.zig', 'src/physics/integrators/rk4.zig',
  'src/render/camera.zig', 'src/render/sky.zig',
  'tests/fixtures/circular.csv', 'tests/fixtures/escape.csv', 'tests/orbit.zig'
]
for (const path of files) {
  mkdirSync(dirname(cwd + '/' + path), {recursive:true})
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
  assert.equal(close, 'dirtree close .git build')
  run(close.split(' ').slice(1))
  const [,path,description] = note.match(/^dirtree annotate (\S+) "([^"]+)"$/)
  run(['annotate', path, description])
  const args = list.split(' ').slice(1)
  const before = readFileSync(cwd + '/.dirtree-state.pb.json', 'utf8')
  const views = {}
  for (const depth of ['', '--depth 1', '--depth 2', '--depth 3'])
   for (const git of ['', '--open .git', '--hide .git'])
    for (const build of ['', '--open build', '--hide build'])
      for (const assets of ['', '--hide assets'])
        for (const notes of ['', '--no-notes'])
          for (const color of ['', '--no-color']) {
            const key = [depth, git, build, assets, notes, color].filter(Boolean).join(' ')
            views[key] = run(args.concat(key ? key.split(' ') : []))
          }
  assert.equal(readFileSync(cwd + '/.dirtree-state.pb.json', 'utf8'), before)
  const bad = spawnSync('dirtree',['--unknown-option'],{cwd,encoding:'utf8',env:{...process.env,LANG:'C'}})
  assert.equal(bad.status,1)
  return {views, help:run(['--help']), files, saved:before, error:bad.stderr.trim(),
    novel:run([...args,'--hide','missions','--close','src'])}
}
