// The text layer stays usable even if WebAssembly or canvas is unavailable.
// @big_o {"function":"terminal.mount","id":"mount_screen","n":"screen cells","work":"cells allocated","model":"O(n)"}
async function mount(host) {
  await GhosttyWeb.init()
  const term = new GhosttyWeb.Terminal({
    cols: 40, rows: 15, fontFamily: '"Berkeley Mono", monospace',
    fontSize: matchMedia('(max-width: 540px)').matches ? 13 : 17,
    scrollback: 0, cursorBlink: false, disableStdin: true,
    theme: {background:'#132738', foreground:'#ffffff', cursor:'#f0cc09',
      black:'#000000', red:'#ff0000', green:'#38de21', yellow:'#ffe50a',
      blue:'#1460d2', magenta:'#ff005d', cyan:'#00bbbb', white:'#bbbbbb',
      brightBlack:'#555555', brightRed:'#f40e17', brightGreen:'#3bd01d',
      brightYellow:'#edc809', brightBlue:'#5555ff', brightMagenta:'#ff55ff',
      brightCyan:'#6ae3fa', brightWhite:'#ffffff', selectionBackground:'#18354f'}
  })
  term.open(host)
  host.querySelector('textarea')?.setAttribute('tabindex','-1')
  return term
}

// @big_o {"function":"terminal.paint","id":"draw_screen","n":"ANSI bytes plus cells","work":"text and screen writes","model":"O(n)"}
function paint(term, output, text) {
  text.textContent = output.replace(/\x1b\[[0-9;]*m/g, '')
  // Keep bold directory names readable on Cobalt2's deep blue background.
  const ansi = output.replaceAll('\x1b[1;34m','\x1b[1;96m').replaceAll('\n','\r\n')
  term?.write('\x1b[?25l\x1b[2J\x1b[H' + ansi)
}
