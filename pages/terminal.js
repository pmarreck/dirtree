// Output only. A new mount fixes Ghostty's row count for this frame.
// @big_o {"function":"TreeTerminal.draw","id":"paint_tree","n":"terminal cells","work":"cell writes","model":"O(n)"}
class TreeTerminal extends HTMLElement {
  connectedCallback() {
    this.mobile = matchMedia('(max-width:540px)')
    this.refit = () => { this.ansi = this.output }
    this.mobile.addEventListener('change',this.refit)
    const output = this.ansi
    delete this.ansi
    this.ansi = output
  }
  disconnectedCallback() {
    this.mobile.removeEventListener('change',this.refit)
    this.renderer?.dispose()
  }
  set ansi(output) {
    this.output = output
    if (!this.isConnected || !output) return
    this.renderer?.dispose()
    try {
      const lines = output.replace(/\x1b\[[0-9;]*m/g,'').split('\n')
      const cols = Math.max(40,...lines.map(line=>line.replace(/[^\x20-\x7e│├└─]/gu,'  ').length))
      const rows = lines.length
      const term = new GhosttyWeb.Terminal({
        cols,rows,fontFamily:ghosttyFont,
        fontSize:this.mobile.matches?13:17,
        scrollback:0,cursorBlink:false,disableStdin:true,
        theme: {background:'#132738', foreground:'#ffffff', cursor:'#f0cc09',
      black:'#000000', red:'#ff0000', green:'#38de21', yellow:'#ffe50a',
      blue:'#1460d2', magenta:'#ff005d', cyan:'#00bbbb', white:'#bbbbbb',
      brightBlack:'#555555', brightRed:'#f40e17', brightGreen:'#3bd01d',
      brightYellow:'#edc809', brightBlue:'#5555ff', brightMagenta:'#ff55ff',
      brightCyan:'#6ae3fa', brightWhite:'#ffffff', selectionBackground:'#18354f'}
      })
      this.renderer = openGhostty(term,this,{editable:false,rows,minCols:cols,maxCols:cols})
      this.terminal = term
      // Ghostty can reuse cells from a disposed frame. Clear them before
      // painting shorter rows (notably after clearing a note or Reset).
      term.write('\x1b[?25l\x1b[3J\x1b[2J\x1b[H'+output.replaceAll('\x1b[1;34m','\x1b[1;96m').replaceAll('\n','\r\n'))
      this.parentElement.scrollTo(0,0)
    } catch {
      this.renderer?.dispose()
      send({kind:'plain'})
    }
  }
  get ansi() { return this.output }
}
