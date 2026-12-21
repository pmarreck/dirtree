// WebAssembly host. No filesystem, clock, process, network or shell imports.
// @big_o {"function":"browser.invoke","id":"wasm_transfer","n":"payload and result bytes","work":"encoded bytes","model":"O(n)"}
function invoke(module, files, saved, args) {
  // The Zig standard library links WASI. Supply only traps, never capabilities.
  const denied = new Proxy({}, {get:(_,name)=>()=>{
    if (name === 'fd_prestat_get') return 8 // WASI EBADF: no preopened directories
    throw Error('Unavailable in browser: '+name)
  }})
  const {exports: guest} = new WebAssembly.Instance(module, {wasi_snapshot_preview1:denied})
  guest._initialize()
  // The demo always lists ".". Bind it before variadic flags so the last
  // target in "--hide .git build" is not consumed as the root path.
  const listing = args[0]?.startsWith('-') && !args.includes('.') &&
    args.some(arg => ['--hide','--show','--open','--close','-o','-c'].includes(arg))
  const bytes = new TextEncoder().encode(JSON.stringify({files,saved,args:listing?['.',...args]:args}))
  if (bytes.length > 131072) throw Error('Sample workspace full. Reset the example.')
  new Uint8Array(guest.memory.buffer,guest.buffer(),bytes.length).set(bytes)
  const length = guest.run(bytes.length)
  if (!length || length > 262144) throw Error('Result exceeded the demo limit.')
  const reply = JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(
    new Uint8Array(guest.memory.buffer,guest.output(),length)))
  const plain = s => s.replace(/\x1b\[[0-9;]*m/g,'').trimEnd()
  return {...reply,ansi:reply.stdout.trimEnd(),stdout:plain(reply.stdout),stderr:plain(reply.stderr)}
}
