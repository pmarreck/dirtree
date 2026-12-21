const byId = id => document.getElementById(id)
const data = JSON.parse(byId('fixture').textContent)
const app = Elm.Main.init({node:byId('workspace'),flags:data})
const send = reply => app.ports.response.send(reply)
const engine = Promise.resolve().then(() =>
  WebAssembly.compile(Uint8Array.from(atob(byId('engine').textContent),c=>c.charCodeAt(0))))
app.ports.request.subscribe(async message => {
  const {kind,id} = message
  if (kind === 'select') {
    requestAnimationFrame(() => {
      const cmd = byId('cmd')
      cmd.focus()
      cmd.setSelectionRange(cmd.value.indexOf("'")+1,cmd.value.length-1)
    })
  } else if (kind === 'copy') {
    try {
      await navigator.clipboard.writeText(message.text)
      send({kind:'copied',id})
    } catch {
      getSelection().selectAllChildren(byId('commands'))
      send({kind:'selected',id})
    }
  } else if (kind === 'run') {
    try {
      send({...invoke(await engine,data.files,message.saved,message.args),id})
    } catch (e) {
      send({kind:'failure',id,code:1,stderr:e.message})
    }
  }
})
window.ready = (async () => {
  try {
    await engine
  } catch {
    send({kind:'unavailable'})
    return
  }
  if (matchMedia('(min-width: 850px) and (not (pointer: coarse))').matches &&
      !location.hash && document.activeElement===document.body) byId('cmd').focus({preventScroll:true})
  try {
    await GhosttyWeb.init()
    send({kind:'terminal'})
    customElements.define('tree-terminal', TreeTerminal)
  } catch {
    send({kind:'plain'})
  }
})()
