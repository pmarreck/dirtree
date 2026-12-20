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
let terminal

// @big_o {"function":"controls.render","id":"select_view","n":"selected output bytes","work":"text copied","model":"O(n)"}
function render() {
  const depth = controls.querySelector('[name=depth]:checked').value
  const key = [depth === '3' ? '' : '--depth ' + depth, ...flags.filter(f => f.checked).map(f => f.value)]
    .filter(Boolean).join(' ')
  cmd.value = key
  commands.textContent = example + (key ? ' ' + key : '')
  copy.textContent = 'Copy commands'
  error.textContent = ''
  paint(terminal, views[key], tree)
}

// @big_o {"function":"controls.apply","id":"read_flags","n":"input characters","work":"tokens matched against four flags","model":"O(n)"}
function apply(input) {
  const words = input.trim().replaceAll('--depth=', '--depth ').split(/\s+/)
  const selected = new Set()
  let depth
  for (let i = 0; i < words.length && words[i]; ++i) {
    if (words[i] === '--depth' && !depth && /^[123]$/.test(words[i+1])) {
      depth = words[++i]
      continue
    }
    const value = ['--open','--hide'].includes(words[i]) ? words[i] + ' ' + words[++i] : words[i]
    if (!flags.some(f => f.value === value) || selected.has(value)) {
      error.textContent = 'Unknown or duplicate option. Try --open build or check the flag list below.'
      return
    }
    selected.add(value)
  }
  controls.querySelector('[value="' + (depth || '3') + '"]').checked = true
  for (const flag of flags) flag.checked = selected.has(flag.value)
  render()
}

controls.onchange = render
reset.onclick = () => apply('')
promptForm.onsubmit = event => {
  event.preventDefault()
  apply(cmd.value)
}
cmd.placeholder = '--open build'
copy.onclick = async () => {
  try {
    await navigator.clipboard.writeText(commands.textContent)
    copy.textContent = 'Copied!'
  } catch {
    getSelection().selectAllChildren(commands)
    copy.textContent = 'Selected for copying'
  }
}
controls.hidden = copy.hidden = reset.hidden = promptForm.hidden = false
statusLine.textContent = 'Plain text view · * marks a closed folder.'
if (matchMedia('(min-width: 850px) and (not (pointer: coarse))').matches && !location.hash) {
  cmd.focus({preventScroll:true})
}
window.ready = mount(tty).then(term => {
  terminal = term
  tty.hidden = false
  const draft = cmd.value
  render()
  cmd.value = draft
  tree.classList.add('sr-only')
  statusLine.textContent = 'Ghostty · Cobalt2 · * marks a closed folder.'
}).catch(() => {
  tty.hidden = true
  terminal = null
  render()
})
