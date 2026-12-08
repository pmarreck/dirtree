# Interactive tree

`dirtree tui` opens the current directory in the terminal's alternate screen.
It uses the existing tree rules, sort order, annotations, and shared state
writer. No separate TUI preferences file. The displayed path is never used
as an argument: rows retain their original filesystem identity.

- Wheel and navigation keys scroll; a left double-click toggles a directory
  and saves, or returns a file. Right-click opens a context menu with Hide,
  Open, Close (directories only), and Return this path.
- File Open launches the OS default app without closing the TUI. Hide saves
  a view rule only; it never changes or deletes the underlying item.
- In the TUI, an explicit saved local Hide or Close beats SCM's visibility
  override. Explicit Open can reveal one level at the saved depth boundary.
  Ordinary listings retain their existing SCM and depth behavior.
- If a path cannot be represented literally by the state format (for example,
  a filename with a newline or glob metacharacters), editing its rule fails
  without writing state. It can still be selected.
- A selection prints the absolute path followed by a newline to stdout after
  restoring the terminal. Quit with q or Escape prints nothing. Terminal UI,
  diagnostics, and opener output must not contaminate a captured path.
- Use a muted header and footer, tree connectors, keyboard focus, a scrollbar,
  and a compact menu. Escape or click away to dismiss a menu.
- Test the screen independently of terminal I/O, then exercise the real CLI
  in a disposable terminal with redirected stdout and an isolated state file.
