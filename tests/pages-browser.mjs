// Local or deployed check: node tests/pages-browser.mjs [https://.../README.html]
import {spawn} from 'node:child_process'
import fs from 'node:fs'
import assert from 'node:assert/strict'
import path from 'node:path'
import {pathToFileURL} from 'node:url'

const url = process.argv[2] || pathToFileURL(path.resolve('.pages-site/README.html')).href
const output = '.pages-preview'
fs.mkdirSync(output,{recursive:true})
const profile = fs.mkdtempSync(path.resolve(output,'profile-'))
const browser = spawn('chromium', ['--headless','--disable-gpu','--no-first-run',
  '--disable-background-networking','--remote-debugging-pipe','--user-data-dir='+profile,'about:blank'],
  {stdio:['ignore','ignore','ignore','pipe','pipe']})
const pending = new Map()
let id = 0
let buf = ''
browser.stdio[4].setEncoding('utf8').on('data', data => {
  buf += data
  let end
  while ((end = buf.indexOf('\0')) !== -1) {
    const msg = JSON.parse(buf.slice(0,end))
    buf = buf.slice(end+1)
    pending.get(msg.id)?.(msg)
    pending.delete(msg.id)
  }
})
const send = (method, params={}, sessionId) => new Promise((resolve,reject) => {
  pending.set(++id, msg => msg.error ? reject(Error(msg.error.message)) : resolve(msg.result))
  browser.stdio[3].write(JSON.stringify({id,method,params,sessionId})+'\0')
})
try {
  for (const width of [1360,390,320]) {
    const {targetId} = await send('Target.createTarget',{url:'about:blank'})
    const {sessionId} = await send('Target.attachToTarget',{targetId,flatten:true})
    const call = (method,params) => send(method,params,sessionId)
    const js = async expression => {
      const r = await call('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true})
      if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text)
      return r.result.value
    }
    await call('Page.enable')
    await call('Emulation.setDeviceMetricsOverride',{width,height:930,deviceScaleFactor:1,mobile:width<600})
    if (width === 320) await call('Page.addScriptToEvaluateOnNewDocument',{source:'window.WebAssembly=undefined'})
    await call('Page.navigate',{url:url+(width===320?'#guide':'')})
    const deadline = Date.now() + 60000
    while (!await js('location.href!=="about:blank" && document.readyState==="complete"')) {
      assert.ok(Date.now() < deadline, 'Navigation stalled')
      await js('new Promise(requestAnimationFrame)')
    }
    await js('window.ready')
    console.log(width,await js('[location.href,document.activeElement.id,document.querySelector("#status")?.textContent,document.querySelector("#tty canvas")?.width,document.querySelector(".screen")?.clientWidth]'))
    assert.equal(await js('document.documentElement.scrollWidth<=innerWidth'), true)
    assert.equal(await js('!!document.querySelector("#tty canvas")'), width!==320)
    assert.equal(await js('document.activeElement.id==="cmd"'), width===1360)
    if(width===320) assert.equal(await js('location.hash'), '#guide')
    await js('new Promise(requestAnimationFrame)')
    fs.writeFileSync(output+'/screen-'+width+'.png', Buffer.from((await call('Page.captureScreenshot')).data,'base64'))
    const initial = await js('tree.textContent')
    assert.match(initial,/Orbital mechanics/)
    const enter = async command => {
      await js('cmd.focus();cmd.select()')
      await call('Input.insertText',{text:command})
      await call('Input.dispatchKeyEvent',{type:'keyDown',key:'Enter',code:'Enter',text:'\r'})
      await call('Input.dispatchKeyEvent',{type:'keyUp',key:'Enter',code:'Enter'})
      return js('tree.textContent')
    }
    const help = await enter('dirtree --help')
    const noted = await enter("dirtree note README.md 'The README'")
    const second = await enter('--depth 2')
    const third = await enter('--depth 3')
    assert.deepEqual({
      help:help.includes('Usage: dirtree'),
      note:/README\.md +# The README/.test(noted),
      deeper:third !== second,
      git:initial.includes('.git/*'),
      taller:await js('document.querySelector(".screen").clientHeight > 360')
    }, {help:true,note:true,deeper:true,git:true,taller:true})
    assert.match(second,/README\.md +# The README/)
    assert.match(third,/kepler\.zig/)
    assert.doesNotMatch(second,/kepler\.zig/)
    assert.match(await enter('dirtree --depth=4'),/rk4\.zig/)
    assert.match(await enter('-h'),/annotate PATH DESC/)
    assert.doesNotMatch(await enter('dirtree --no-notes'), /The README|Orbital mechanics/)
    assert.match(await enter('dirtree'),/The README/)
    assert.match(await js('commands.textContent'),/dirtree note README.md 'The README'/)
    assert.match(await enter('note README.md "Pilot\'s <guide>"'),/Pilot's <guide>/)
    assert.equal(await js('tree.children.length'),0)
    assert.ok((await js('commands.textContent')).includes("README.md 'Pilot'\\''s <guide>'"))
    assert.doesNotMatch(await enter("note README.md ''"),/The README/)
    assert.match(await enter('annotate tests/orbit.zig "Test suite"'),/    └── orbit.zig +# Test suite/)
    assert.match(await js('tree.textContent'),/orbit.zig +# Orbital mechanics/)
    assert.doesNotMatch(await enter('dirtree --hide .git build'),/\.git\/|build\//)
    assert.match(await enter('dirtree --open .git'),/HEAD/)
    assert.match(await enter("note missing 'Impossible'"),/HEAD/)
    assert.ok(await js('error.textContent'))
    assert.doesNotMatch(await enter('dirtree hide .git build'), /\.git\/|build\//)
    assert.doesNotMatch(await enter('dirtree --depth 2'), /\.git\/|build\//)
    assert.match(await enter('dirtree --show .git'), /\.git\/\*/)
    assert.doesNotMatch(await enter('dirtree'), /\.git\/|build\//)
    await enter('show .git build')
    assert.match(await enter('open .git build'), /HEAD/)
    assert.match(await enter('--close .git'), /\.git\/\*/)
    assert.match(await enter('dirtree'), /HEAD/)
    assert.match(await enter('dirtree close .git build'), /\.git\/\*/)
    assert.doesNotMatch(await enter('dirtree'), /HEAD|orbit\.o/)
    await js('document.querySelector(\'input[name=".git"][value="--hide"]\').click()')
    assert.doesNotMatch(await js('tree.textContent'),/\.git\//)
    await js('document.getElementById("help").click()')
    assert.match(await js('tree.textContent'), /Usage: dirtree/)
    await js('document.getElementById("help").click()')
    assert.doesNotMatch(await js('tree.textContent'),/\.git\//)
    await js('reset.click()')
    assert.equal(await js('tree.textContent'),initial)
    await js('document.querySelector(\'input[name="build"][value="--open"]\').click()')
    assert.match(await js('tree.textContent'),/orbit\.o/)
    if (width !== 320) {
      const lines = await js('Array.from({length:terminal.rows},(_,i)=>terminal.buffer.active.getLine(i)?.translateToString(true))')
      assert.match(lines.join(' '),/orbit\.o/)
      assert.equal(lines[0],'~/orbit/')
      assert.match(lines.at(-1),/orbit\.zig$/)
      assert.ok(await js('screenArea.scrollHeight > screenArea.clientHeight'))
    }
    await js('cmd.focus();cmd.select()')
    await call('Input.insertText',{text:'--hide assets --depth=1'})
    await call('Input.dispatchKeyEvent',{type:'keyDown',key:'Enter',code:'Enter',text:'\r'})
    await call('Input.dispatchKeyEvent',{type:'keyUp',key:'Enter',code:'Enter'})
    const filtered = await js('tree.textContent')
    assert.match(filtered,/src\/\*/)
    assert.doesNotMatch(filtered,/assets|orbit\.o/)
    await js('cmd.value="; echo unsafe";promptForm.requestSubmit()')
    assert.equal(await js('tree.textContent'),filtered)
    assert.ok(await js('error.textContent'))
    await js('reset.click()')
    assert.equal(await js('tree.textContent'),initial)
    assert.equal(await js('error.textContent'), '')
    assert.equal(await js('getComputedStyle(document.querySelector("summary")).cursor'), 'pointer')
    await call('Emulation.setScriptExecutionDisabled',{value:true})
    await call('Page.reload',{ignoreCache:true})
    while (!await js('document.readyState==="complete" && !window.ready')) {
      assert.ok(Date.now() < deadline, 'Static reload stalled')
      await new Promise(setImmediate)
    }
    assert.equal(await js('document.querySelector("#tree").textContent'),initial)
    assert.equal(await js('document.documentElement.scrollWidth<=innerWidth && document.images[0].naturalWidth>0'),true)
    await send('Target.closeTarget',{targetId})
  }
} finally {
  await send('Browser.close')
}
console.log('Browser checks passed')
