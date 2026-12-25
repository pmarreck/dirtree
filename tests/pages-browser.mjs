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
const exceptions = []
let id = 0
let buf = ''
browser.stdio[4].setEncoding('utf8').on('data', data => {
  buf += data
  let end
  while ((end = buf.indexOf('\0')) !== -1) {
    const msg = JSON.parse(buf.slice(0,end))
    buf = buf.slice(end+1)
    if (msg.method === 'Runtime.consoleAPICalled' && msg.params.type === 'error') exceptions.push(msg.params.args.map(arg=>arg.value))
    if (msg.method === 'Runtime.exceptionThrown') exceptions.push(msg.params.exceptionDetails.exception?.description)
    pending.get(msg.id)?.(msg)
    pending.delete(msg.id)
  }
})
const send = (method, params={}, sessionId) => new Promise((resolve,reject) => {
  pending.set(++id, msg => msg.error ? reject(Error(msg.error.message)) : resolve(msg.result))
  browser.stdio[3].write(JSON.stringify({id,method,params,sessionId})+'\0')
})
try {
  for (const width of [1360,390,320,3440,321,322]) {
    const {targetId} = await send('Target.createTarget',{url:'about:blank'})
    const {sessionId} = await send('Target.attachToTarget',{targetId,flatten:true})
    const call = (method,params) => send(method,params,sessionId)
    const js = async expression => {
      const r = await call('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true})
      if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text)
      return r.result.value
    }
    await call('Page.enable')
    await call('Runtime.enable')
    const frame = () => js('new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(()=>done(true))))')
    const click = async expression => { await js(expression); await frame() }
    await call('Emulation.setDeviceMetricsOverride',{width,height:width===3440?1440:930,deviceScaleFactor:1,mobile:width<600})
    if (width === 321) await call('Page.addScriptToEvaluateOnNewDocument',{source:'window.customElements.define = () => {throw Error("No canvas")}'})
    if (width === 322) await call('Page.addScriptToEvaluateOnNewDocument',{source:'window.WebAssembly=undefined'})
    await call('Page.navigate',{url:url+(width===320?'#guide':'')})
    const deadline = Date.now() + 60000
    while (!await js('location.href!=="about:blank" && document.readyState==="complete"')) {
      assert.ok(Date.now() < deadline, 'Navigation stalled')
      await js('new Promise(requestAnimationFrame)')
    }
    await js('window.ready.then(()=>true)')
    await frame()
    console.log(width,await js('[location.href,document.activeElement.id,document.querySelector("#status")?.textContent,document.querySelector("#tty canvas")?.width,document.querySelector(".screen")?.clientWidth]'))
    assert.equal(await js('document.documentElement.scrollWidth<=innerWidth'), true)
    assert.equal(await js('!!document.querySelector("#tty canvas")'), ![321,322].includes(width))
    assert.equal(await js('document.activeElement.id==="cmd"'), width>=1360)
    if(width===320) assert.equal(await js('location.hash'), '#guide')
    await js('new Promise(requestAnimationFrame)')
    fs.writeFileSync(output+'/screen-'+width+'.png', Buffer.from((await call('Page.captureScreenshot')).data,'base64'))
    const initial = await js('tree.textContent')
    assert.match(initial,/Orbital mechanics/)
    if (width===322) {
      assert.equal(await js('cmd.disabled && error.textContent.includes("WebAssembly unavailable")'),true)
      assert.match(await js('document.querySelector("#guide").textContent'),/Usage: dirtree/)
      await send('Target.closeTarget',{targetId})
      continue
    }
    const enter = async command => {
      await js('cmd.focus();cmd.select()')
      await call('Input.insertText',{text:command})
      await call('Input.dispatchKeyEvent',{type:'keyDown',key:'Enter',code:'Enter',text:'\r'})
      await call('Input.dispatchKeyEvent',{type:'keyUp',key:'Enter',code:'Enter'})
      await frame()
      return js('tree.textContent')
    }
    const key = async key => {
      const virtual = {ArrowLeft:37,ArrowUp:38,ArrowRight:39,ArrowDown:40,Home:36,End:35,Delete:46,Backspace:8,Enter:13}
      const event = {key,code:key,windowsVirtualKeyCode:virtual[key]}
      await call('Input.dispatchKeyEvent',{type:'keyDown',...event,text:key==='Enter'?'\r':''})
      await call('Input.dispatchKeyEvent',{type:'keyUp',...event})
      await frame()
    }
    await js('cmd.focus()')
    await call('Input.insertText',{text:"note README.md '82 2'"})
    await key('Home')
    assert.equal(await js('cmd.selectionStart'),0)
    await key('End')
    await key('ArrowLeft')
    await key('ArrowLeft')
    await key('Backspace')
    await call('Input.insertText',{text:' ♥ '})
    await key('Delete')
    await key('ArrowLeft')
    await key('ArrowRight')
    assert.equal(await js('cmd.selectionStart'),"note README.md '82 ♥ ".length)
    await call('Input.insertText',{text:'8'})
    await key('Enter')
    assert.match(await js('tree.textContent'),/README.md +# 82 ♥ 8/)
    await call('Input.insertText',{text:'draft'})
    await key('ArrowUp')
    assert.equal(await js('cmd.value'),"note README.md '82 ♥ 8'")
    await key('ArrowDown')
    assert.equal(await js('cmd.value'),'draft')
    await click('reset.click()')
    if (width===1360) {
      await js('cmd.focus()')
      await call('Input.insertText',{text:'--depth 2'})
      await key('ArrowLeft')
      await call('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:2,mobile:false})
      await frame()
      assert.deepEqual(await js('[document.activeElement.id,cmd.value,cmd.selectionStart,document.documentElement.scrollWidth<=innerWidth]'),['cmd','--depth 2',8,true])
      await call('Emulation.setDeviceMetricsOverride',{width,height:930,deviceScaleFactor:1,mobile:false})
      await frame()
      await key('Enter')
      assert.doesNotMatch(await js('tree.textContent'),/kepler\.zig/)
    }
    const novel = await enter('dirtree --hide missions --close src')
    assert.doesNotMatch(novel, /missions\/|kepler\.zig/, 'run arbitrary fixture paths')
    assert.match(novel, /src\/\*/)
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
    assert.doesNotMatch(await enter('depth 2'), /kepler\.zig/)
    assert.match(await enter('--depth=3'), /kepler\.zig/)
    assert.doesNotMatch(await enter('dirtree'), /kepler\.zig/)
    await enter('depth=4')
    await enter('color off')
    assert.equal(await js('document.querySelector("[value=--no-color]").checked'),true)
    await enter('color on')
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
    await click('document.querySelector(\'input[name="depth"][value="3"]\').click()')
    assert.match(await js('tree.textContent'), /\.git\/\*/)
    assert.doesNotMatch(await enter('dirtree'), /\.git\/|build\//)
    await enter('show .git build')
    assert.match(await enter('open .git build'), /HEAD/)
    assert.match(await enter('--close .git'), /\.git\/\*/)
    assert.match(await enter('dirtree'), /HEAD/)
    assert.match(await enter('dirtree close .git build'), /\.git\/\*/)
    assert.doesNotMatch(await enter('dirtree'), /HEAD|orbit\.o/)
    await click('document.querySelector(\'input[name=".git"][value="--hide"]\').click()')
    assert.doesNotMatch(await js('tree.textContent'),/\.git\//)
    await click('document.getElementById("help").click()')
    assert.match(await js('tree.textContent'), /Usage: dirtree/)
    await click('document.getElementById("help").click()')
    assert.doesNotMatch(await js('tree.textContent'),/\.git\//)
    await click('reset.click()')
    assert.equal(await js('tree.textContent'),initial)
    await click('document.querySelector(\'input[name="build"][value="--open"]\').click()')
    assert.match(await js('tree.textContent'),/orbit\.o/)
    if (width !== 321) {
      const lines = await js('Array.from({length:tty.terminal.rows},(_,i)=>tty.terminal.buffer.active.getLine(i)?.translateToString(true))')
      assert.match(lines.join(' '),/orbit\.o/)
      assert.equal(lines[0],'~/orbit/')
      assert.match(lines.at(-1),/orbit\.zig$/)
      assert.equal(lines.join('\n'),await js('tree.textContent'))
      // On a 1440px-tall display the whole build tree fits. Opening both
      // directories exercises overflow even with that larger viewport.
      assert.match(await enter('--open build --open .git'), /HEAD/)
      assert.ok(await js('tty.parentElement.scrollHeight > tty.parentElement.clientHeight'))
    }
    const filtered = await enter('--hide assets --depth=1')
    assert.match(filtered,/src\/\*/)
    assert.doesNotMatch(filtered,/assets|orbit\.o/)
    for (const bad of ['--depth 0','--depth 5','--depth 1 --depth 2','--hide unknown','note README.md','note README.md "unfinished','; echo unsafe']) {
      assert.equal(await enter(bad),filtered)
      assert.match(await js('error.textContent'),/Exit [12]/)
    }
    assert.equal(await js('tree.textContent'),filtered)
    assert.ok(await js('error.textContent'))
    await click('reset.click()')
    assert.equal(await js('tree.textContent'),initial)
    assert.equal(await js('error.textContent'), '')
    assert.equal(await js('getComputedStyle(document.querySelector("summary")).cursor'), 'pointer')
    assert.equal(await js('document.querySelector("footer a").href'), 'https://usgraphics.com/products/berkeley-mono')
    assert.equal(await js('document.querySelector("footer a[href*=Cobalt2]")?.getClientRects().length > 0'),true)
    assert.equal(await js('getComputedStyle(document.querySelector("footer a")).cursor'),'pointer')
    if (width===3440) assert.equal(await js('replay.offsetLeft>demo.offsetLeft && demo.clientWidth>1100'),true)
    const {x,y} = await js(`(() => {
      const el = document.querySelector("details:last-of-type summary")
      el.focus()
      el.scrollIntoView({block:"center"})
      const r = el.getBoundingClientRect()
      return {x:r.left+r.width/2,y:r.top+r.height/2}
    })()`)
    await call('Input.dispatchMouseEvent',{type:'mouseMoved',x,y})
    assert.equal(await js('getComputedStyle(document.elementFromPoint('+x+','+y+')).cursor'),'pointer')
    if (width < 600) {
      await call('Emulation.setTouchEmulationEnabled',{enabled:true})
      await call('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y}]})
      await call('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]})
      await frame()
    } else await key('Enter')
    assert.equal(await js('document.querySelector("details:last-of-type").open'),true)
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
assert.deepEqual(exceptions,[])
console.log('Browser checks passed')
