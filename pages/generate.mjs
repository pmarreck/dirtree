import {execFileSync} from 'node:child_process'
import {readFileSync, writeFileSync} from 'node:fs'
import {stripVTControlCharacters} from 'node:util'
import {capture} from './orbit.mjs'

const [, , source, destination, elm, engine, adapter, license] = process.argv
const md = readFileSync(source, 'utf8')
const [, lead, example] = md.match(/\n\n(\*\*Show [^]*?)\n\n```sh\n([^]*?)\n```/)
const details = md.split('### Interactive tree\n')[1].split('### Mode environment variables')[0]
const {views, help, saved, files, novel, error} = capture(example)
writeFileSync('oracle.json',json({views,help,novel,error}))
const [close,note,base] = example.split('\n')
const fixture = {files,saved,example:close+'\n'+note,base,
  stdout:stripVTControlCharacters(views['']),ansi:views[''],stderr:'',
  depth:4,color:true,notes:true,git:'--close',build:'--close',assets:false}

// @big_o {"function":"generate.markdown","id":"readme_sections","n":"bytes of flat README prose","work":"text processed","model":"O(n)"}
function markdown(input) {
  return execFileSync('pandoc', ['-f', 'gfm-raw_html', '-t', 'html5', '--wrap=none'],
    {input, encoding:'utf8'})
}

// @big_o {"function":"generate.escape","id":"html_escape","n":"source characters","work":"characters escaped","model":"O(n)"}
function escape(text) {
  return text.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
}

// @big_o {"function":"generate.json","id":"inline_json","n":"serialized bytes","work":"bytes encoded","model":"O(n)"}
function json(value) {
  return JSON.stringify(value).replaceAll('<','\\u003c')
}

// @big_o {"function":"generate.asset","id":"inline_asset","n":"asset bytes","work":"bytes read","model":"O(n)"}
function asset(path) {
  return readFileSync(new URL(path, import.meta.url), 'utf8')
}

const fields = {
  LEAD: markdown(lead), EXAMPLE: escape(example), GUIDE: markdown('### Interactive tree\n' + details),
  TREE: escape(fixture.stdout), FIXTURE: json(fixture), HELP: escape(stripVTControlCharacters(help)),
  ENGINE: readFileSync(engine,'base64'), HOST: asset('engine.js'),
  ELM: readFileSync(elm,'utf8').replace(/<\/script/gi,'<\\/script'),
  ADAPTER: readFileSync(adapter,'utf8').replace(/^export /gm,''),
  FRONT: json({schema:1, kind:'guide', title:'dirtree', language:'en', sources:['README.md'], demo:'orbit'}),
  ICON: encodeURIComponent(asset('icon.svg')),
  STYLE: asset('style.css'), TERMINAL: asset('terminal.js'), STARTUP: asset('startup.js'),
  GHOSTTY: readFileSync('package/dist/ghostty-web.umd.cjs', 'utf8').replace(/<\/script/gi, '<\\/script'),
  LICENSE: ['package/LICENSE',license,'pcre-license'].map(path=>escape(readFileSync(path,'utf8'))).join('\n\n'),
}
const html = asset('page.html').replace(/@@([A-Z]+)@@/g, (marker, key) => fields[key] ?? marker)
writeFileSync(destination + '/README.html', html)
