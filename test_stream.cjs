// Local test only. The in-process Python fixture has no device or serial connection.
const {chromium} = require('playwright')
const {spawn} = require('node:child_process')
const assert = require('node:assert/strict')
const fixture = spawn(process.env.PYTHON || 'python', ['-u','-c',`
from PIL import Image
import io, time, threading, kvm
from test_kvm import Port
h = kvm.server(Port(),False,0)
img = io.BytesIO()
Image.new("RGB",(844,390),"navy").save(img,"JPEG")
def update():
    while not h.port.writes or not any(b" mt " in w for w in h.port.writes):
        h.frame = time.monotonic(), img.getvalue()
        time.sleep(.02)
threading.Thread(target=update,daemon=True).start()
print(h.host)
h.serve_forever()
`], {stdio:['ignore','pipe','inherit']})
;(async()=>{
  let browser
  try {
    const host = await new Promise((resolve,reject)=>{
      fixture.stdout.once('data', b=>resolve(b.toString().trim()))
      fixture.on('exit',()=>reject(Error('fixture exited')))
    })
    browser = await chromium.launch({channel:process.env.EDGE?'msedge':undefined,args:['--no-proxy-server']})
    const page = await browser.newPage()
    page.setDefaultTimeout(6000)
    const events=[]
    page.on('request',r=>{if(r.url().endsWith('/input')) events.push(r.postDataJSON())})
    await page.goto('http://'+host)
    await page.waitForFunction(()=>document.querySelector('canvas').width===844)
    const box=await page.locator('#view').boundingBox()
    await page.keyboard.down('Alt')
    await page.mouse.move(box.x+box.width*.25,box.y+box.height*.5)
    await page.mouse.down()
    await page.waitForFunction(()=>!ready && !busy)
    const frame=events.find(x=>x.points).points
    assert.equal(frame.length,2)
    assert.ok(Math.abs(frame[0][1]-2500)<30)
    assert.equal(frame[0][1]+frame[1][1],10000)
    assert.equal(events.at(-1).key,'lift')
    console.log('Synthetic landscape JPEG, two touches and stale release passed')
  } finally {
    fixture.kill()
    if(browser) await browser.close()
  }
})().catch(e=>{console.error(e);process.exitCode=1})
