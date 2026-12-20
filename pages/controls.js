const views = JSON.parse(document.getElementById('views').textContent)
const tree = document.getElementById('tree')
const tty = document.getElementById('tty')
const cmd = document.getElementById('cmd')
const promptForm = document.getElementById('prompt')
const commands = document.getElementById('commands')
const example = commands.textContent
const copy = document.getElementById('copy')
const reset = document.getElementById('reset')
const controls = document.getElementById('controls')
const statusLine = document.getElementById('status')
const error = document.getElementById('error')
const flags = [...controls.querySelectorAll('[type=checkbox]')]
const screenArea = tree.parentElement
const helpButton = document.getElementById('help')
const help = document.getElementById('supported').textContent + '\n\nFull CLI reference (not all options work in the demo)\n\n' +
  JSON.parse(document.getElementById('native-help').textContent)
const paths = new Set(rows(views['--open .git --open build']).slice(1).map(row => row.path))
const notes = new Map()
const [fold, initialNote, list] = example.split('\n')
let saved = parse('')
let current = saved
let terminal
let readingHelp = false

// @big_o {"function":"controls.render","id":"select_view","n":"listing plus saved note bytes","work":"text copied","model":"O(n)"}
function render() {
  const {key,depth,open,hidden,options} = current
  for (const radio of controls.querySelectorAll('input[type=radio]')) {
    const mode = hidden.has(radio.name) ? '--hide' : open.has(radio.name) ? '--open' : '--close'
    radio.checked = radio.value === (radio.name === 'depth' ? depth : mode)
  }
  for (const flag of flags) flag.checked = (
    flag.value === '--hide assets' ? hidden.has('assets') : options.has(flag.value))
  const sequence = [fold, initialNote]
  for (const path of saved.open) sequence.push('dirtree open ' + path)
  for (const path of saved.hidden) sequence.push('dirtree hide ' + path)
  for (const [path,note] of notes) {
    sequence.push("dirtree note " + path + " '" + note.replaceAll("'", "'\\''") + "'")
  }
  sequence.push(list + (current.command ? ' ' + current.command : ''))
  commands.textContent = sequence.join('\n')
  copy.textContent = 'Copy commands'
  error.textContent = ''
  helpButton.textContent = readingHelp ? 'Back to tree' : '--help'
  tty.hidden = readingHelp || !terminal
  tree.classList.toggle('sr-only', !tty.hidden)
  tree.classList.toggle('help', readingHelp)
  const output = readingHelp ? help : annotate(views[key],notes,key)
  document.getElementById('count').textContent = readingHelp ? 'Help' : output.split('\n').length + ' lines'
  paint(tty.hidden ? null : terminal, output, tree)
  screenArea.scrollTo(0,0)
}

// @big_o {"function":"controls.apply","id":"read_flags","n":"input and resulting view bytes","work":"characters read and written","model":"O(n)"}
function apply(input) {
  let request
  try {
    request = parse(input,saved)
    if (request.path !== undefined && !paths.has(request.path)) throw Error('Choose a path in the sample tree.')
  } catch (failure) {
    error.textContent = failure.message
    return
  }
  readingHelp = !!request.help
  if (request.path !== undefined) {
    notes.set(request.path,request.note)
  } else if (request.save) {
    saved = request
    current = parse('',saved)
  } else if (!readingHelp) {
    current = request
  }
  cmd.value = ''
  render()
}

controls.onchange = () => {
  const parts = []
  for (const radio of controls.querySelectorAll('input[type=radio]:checked')) {
    if (radio.name === 'depth') {
      if (radio.value !== '4') parts.push('--depth ' + radio.value)
      continue
    }
    if (radio.value === '--hide') {
      if (!saved.hidden.has(radio.name)) parts.push('--hide ' + radio.name)
    } else {
      if (saved.hidden.has(radio.name)) parts.push('--show ' + radio.name)
      if ((radio.value === '--open') !== saved.open.has(radio.name)) parts.push(radio.value + ' ' + radio.name)
    }
  }
  if (saved.hidden.has('assets') && !flags.find(f => f.value === '--hide assets').checked) parts.push('--show assets')
  apply([...parts,...flags.filter(f => f.checked).map(f => f.value)].join(' '))
  cmd.value = 'dirtree' + (current.command ? ' ' + current.command : '')
  cmd.setSelectionRange(0,cmd.value.length)
}
reset.onclick = () => {
  notes.clear()
  saved = parse('')
  apply('')
}
helpButton.onclick = () => {
  readingHelp = !readingHelp
  render()
}
document.getElementById('try-note').onclick = event => {
  cmd.value = event.currentTarget.textContent
  cmd.focus()
  cmd.setSelectionRange(cmd.value.indexOf("'") + 1, cmd.value.length - 1)
}
promptForm.onsubmit = event => {
  event.preventDefault()
  apply(cmd.value)
}
cmd.placeholder = 'dirtree'
copy.onclick = async () => {
  try {
    await navigator.clipboard.writeText(commands.textContent)
    copy.textContent = 'Copied!'
  } catch {
    getSelection().selectAllChildren(commands)
    copy.textContent = 'Selected for copying'
  }
}
controls.hidden = copy.hidden = reset.hidden = promptForm.hidden = helpButton.hidden = false
render()
statusLine.textContent = 'Plain text view · * marks a closed folder.'
if (matchMedia('(min-width: 850px) and (not (pointer: coarse))').matches && !location.hash) {
  cmd.focus({preventScroll:true})
}
window.ready = mount(tty).then(term => {
  terminal = term
  render()
  statusLine.textContent = 'Ghostty · Cobalt2 · * marks a closed folder.'
}).catch(() => {
  tty.hidden = true
  terminal = null
  render()
})
