// Parse a bounded command, never evaluate it as a shell expression.
// @big_o {"function":"model.parse","id":"demo_command","n":"input characters","work":"tokens inspected","model":"O(n)"}
function parse(input, saved = {open: new Set(), hidden: new Set()}) {
  if (input.length > 256 || /[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(input)) {
    throw Error('Use one line of at most 256 characters.')
  }
  const command = input.trim().replace(/^dirtree(?:\s+|$)/, '')
  if (command === '--help' || command === '-h') return {help:true}
  if (/^(note|annotate)\b/.test(command)) {
    const match = command.match(/^(?:note|annotate)\s+(\S+)\s+(?:'([^']*)'|"([^"]*)"|([^'"\s]+))$/)
    if (!match) throw Error("Try: dirtree note README.md 'The README'")
    const note = match[2] ?? match[3] ?? match[4]
    if (note.length > 120) throw Error('Use a note of at most 120 characters.')
    return {path:match[1].replace(/^\.\//, '').replace(/\/$/, ''), note}
  }
  const words = command ? command.split(/\s+/) : []
  const save = ['open','close','show','hide'].includes(words[0]) ? '--' + words[0] : null
  if (save) {
    words[0] = save
    if (words.slice(1).some(word => word.startsWith('-'))) throw Error('Use one saved command at a time.')
  }
  const open = new Set(saved.open)
  const hidden = new Set(saved.hidden)
  const seen = new Set()
  const options = new Set()
  let depth
  for (let i = 0; i < words.length; ++i) {
    const word = words[i]
    if (word === '--depth' || word === '-d' || word.startsWith('--depth=')) {
      const value = word.startsWith('--depth=') ? word.slice(8) : words[++i]
      if (depth || !/^[1-4]$/.test(value)) throw Error('Choose one depth from 1 to 4.')
      depth = value
    } else if (['--open', '--close', '--hide', '--show'].includes(word)) {
      if (!words[i+1] || words[i+1].startsWith('-')) throw Error('Name a folder after ' + word + '.')
      while (words[i+1] && !words[i+1].startsWith('-')) {
        const path = words[++i].replace(/\/$/, '')
        if (!['build','.git'].includes(path) && !(path === 'assets' && ['--hide','--show'].includes(word))) {
          throw Error('Open or close .git and build. Hide or show .git, build and assets.')
        }
        const group = word === '--open' || word === '--close' ? open : hidden
        const id = (group === open ? 'fold:' : 'visibility:') + path
        if (seen.has(id)) throw Error('Choose one view for ' + path + '.')
        seen.add(id)
        if (word === '--open' || word === '--hide') group.add(path)
        else group.delete(path)
      }
    } else if (word === '--sort' && words[i+1] === 'alpha') {
      ++i
    } else if (['--no-color','--no-notes','--asc','--no-icons','--decorated','--no-hyperlinks'].includes(word) && !options.has(word)) {
      options.add(word)
    } else {
      throw Error('Unknown or duplicate option. Type --help for the demo commands.')
    }
  }
  const parts = []
  if (depth && depth !== '4') parts.push('--depth ' + depth)
  for (const path of ['.git','build','assets']) {
    if (hidden.has(path)) parts.push('--hide ' + path)
    else if (open.has(path)) parts.push('--open ' + path)
  }
  for (const flag of ['--no-notes','--no-color']) if (options.has(flag)) parts.push(flag)
  return {key:parts.join(' '), depth:depth || '4', open, hidden, options, save, command}
}

// Capture format: fixed ASCII names, no icons or hyperlinks, four columns per level.
// Retain the full path so two orbit.zig files never share a note.
// @big_o {"function":"model.rows","id":"demo_paths","n":"listing bytes at depth <=4","work":"bytes scanned","model":"O(n)"}
function rows(view) {
  const parents = []
  return view.split('\n').map((line, index) => {
    if (!index) return {line}
    const [name, original] = line.split(/ +(?:\x1b\[2m)?# /)
    const plain = name.replace(/\x1b\[[0-9;]*m/g, '')
    const [,prefix,base] = plain.match(/^((?:│   |    )*[├└]── )([^/]+)/)
    parents.length = prefix.length / 4 - 1
    parents.push(base)
    return {line:name, path:parents.join('/'), width:plain.length, note:original?.replace(/\x1b\[0m$/, '')}
  })
}

// @big_o {"function":"model.annotate","id":"demo_notes","n":"listing plus note bytes","work":"bytes copied and one lookup per entry","model":"O(n)"}
function annotate(view, notes, key) {
  if (!notes.size || key.includes('--no-notes')) return view
  const entries = rows(view)
  let gutter = 0
  for (const entry of entries) {
    if (!entry.path) continue
    entry.note = notes.get(entry.path) ?? entry.note
    if (entry.note) gutter = Math.max(gutter,entry.width + 1)
  }
  return entries.map(({line,width,note}) => {
    if (!note) return line
    const comment = '# ' + note
    return line + ' '.repeat(Math.max(1,Math.min(gutter,40) - width)) +
      (key.includes('--no-color') ? comment : '\x1b[2m' + comment + '\x1b[0m')
  }).join('\n')
}
