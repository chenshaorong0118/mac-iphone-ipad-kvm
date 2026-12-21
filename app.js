const $ = s => document.querySelector(s)
const view = $('#view'), canvas = $('canvas'), ctx = canvas.getContext('2d')
const bridge = window.webkit?.messageHandlers?.pad
let stamp = '', ready = demo, native = false, busy = false, queue = [], points = []
let pointer = null, double = false, last = 0
const shape = p => p.map(t => t[0]).join(',')
function draw(p) {
  points = p
  $('#marks').replaceChildren(...p.map(([,x,y]) => {
    const dot = document.createElement('i')
    dot.style.left = x/100+'%'
    dot.style.top = y/100+'%'
    return dot
  }))
}
async function drain() {
  if (busy) return
  busy = true
  while (queue.length) {
    const {body, frame} = queue.shift()
    try {
      const r = await fetch('/input', {method:'POST', headers:{'X-KVM':token,'X-Frame':frame},
        body:JSON.stringify(body)})
      const msg = await r.text()
      if (!r.ok) throw Error(msg)
      $('output').textContent = demo ? msg : (body.points?.length ? body.points.length+' 指' : '已发送')
    } catch(e) {
      $('output').textContent = e.message
      queue = []
      pointer = null
      native = false
      draw([])
      layout()
    }
  }
  busy = false
}
function submit(body) {
  if (!ready && body.key !== 'lift') return
  const prev = queue[queue.length-1]?.body.points
  if (prev && body.points && shape(prev) === shape(body.points) && queue.length > 1 &&
      shape(queue[queue.length-2].body.points || []) === shape(prev)) queue.pop()
  queue.push({body, frame:stamp})
  if (queue.length > 15) return stopAll()
  drain()
}
function update(p) {
  if (!ready || (!points.length && !p.length)) return
  draw(p)
  last = performance.now()
  submit({points:p})
}
function stopAll() {
  queue = []
  native = false
  pointer = null
  draw([])
  layout()
  submit({key:'lift'})
}
function layout() {
  const m = $('main')
  const scale = Math.min((m.clientWidth-32)/canvas.width,(m.clientHeight-32)/canvas.height)
  view.style.width = canvas.width*scale+'px'
  view.style.height = canvas.height*scale+'px'
  const r = view.getBoundingClientRect()
  if (bridge) {
    $('#mode').disabled = !ready
    $('#mode').textContent = native ? '退出原生触控板' : '启用原生触控板'
    bridge.postMessage([native ? 1 : 0,r.left,r.top,r.width,r.height])
  }
}
window.padFrame = p => { if (native) update(p) }
$('#mode').onclick = () => {
  if (native) stopAll()
  else if (ready && !points.length) { native = true; layout() }
}
function mouse(e) {
  const r = view.getBoundingClientRect()
  const unit = v => Math.round(Math.max(0,Math.min(1,v))*10000)
  const x = unit((e.clientX-r.left)/r.width), y = unit((e.clientY-r.top)/r.height)
  update(double ? [[0,x,y],[1,10000-x,10000-y]] : [[0,x,y]])
}
view.onpointerdown = e => {
  if (native || !ready || e.button || pointer !== null) return
  pointer = e.pointerId
  double = e.altKey
  view.setPointerCapture(pointer)
  mouse(e)
}
view.onpointermove = e => { if (pointer === e.pointerId) mouse(e) }
view.onpointerup = view.onpointercancel = view.onlostpointercapture = e => {
  if (pointer === e.pointerId) { pointer = null; update([]) }
}
setInterval(() => {
  if (points.length && performance.now()-last > 120) update(points)
},70)
$('#stop').onclick = stopAll
window.onblur = window.onpagehide = () => { if (points.length || native) stopAll() }
window.onkeydown = e => { if (e.key === 'Escape') stopAll() }
$('#orient').onchange = e => { stopAll(); submit({orient:e.target.selectedIndex}) }
document.querySelectorAll('[data-key]').forEach(b => b.onclick = () => {
  if (!points.length) submit({key:b.dataset.key})
})
$('form').onsubmit = e => {
  e.preventDefault()
  if (!points.length && $('input').value) submit({text:$('input').value})
}
window.onresize = layout
layout()
async function refresh() {
  let url
  try {
    const r = await fetch('/frame', {headers:{'X-KVM':token}})
    if (!r.ok) throw Error()
    const img = new Image()
    img.src = url = URL.createObjectURL(await r.blob())
    await img.decode()
    if (canvas.width !== img.width || canvas.height !== img.height) {
      if (points.length || native) stopAll()
      canvas.width = img.width
      canvas.height = img.height
      layout()
    }
    ctx.drawImage(img,0,0)
    stamp = r.headers.get('X-Frame')
    if (!ready) { ready = true; layout(); submit({orient:$('#orient').selectedIndex}) }
    $('#state').textContent = 'AirPlay · '+img.width+' × '+img.height
  } catch {
    if (ready) {
      ready = false
      stopAll()
      ctx.clearRect(0,0,canvas.width,canvas.height)
      $('#state').textContent = '等待 AirPlay · MacKVM'
    }
  } finally {
    if (url) URL.revokeObjectURL(url)
    setTimeout(refresh,ready ? 28 : 400)
  }
}
if (demo) {
  $('#state').textContent = '离线演示 · 不连接设备'
  ctx.fillStyle = '#203139'
  ctx.fillRect(0,0,390,844)
  ctx.strokeStyle = '#52807e'
  for (let r=35;r<200;r+=48) {
    ctx.beginPath(); ctx.arc(195,422,r,0,Math.PI*2); ctx.stroke()
  }
  ctx.fillStyle = '#92ddc4'
  ctx.font = '20px system-ui'
  ctx.textAlign = 'center'
  ctx.fillText('触点测试',195,156)
} else refresh()
