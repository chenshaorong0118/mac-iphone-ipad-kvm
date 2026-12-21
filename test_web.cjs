// Run against python kvm.py --demo
const {chromium} = require('playwright')
const assert = require('node:assert/strict')
;(async()=>{
  const browser = await chromium.launch({channel:process.env.EDGE ? 'msedge' : undefined,args:['--no-proxy-server']})
  try {
    const page = await browser.newPage()
    const events = []
    page.on('request', r => { if (r.url().endsWith('/input')) events.push(r.postDataJSON()) })
    await page.addInitScript(()=>{window.webkit={messageHandlers:{pad:{postMessage(){}}}}})
    page.setDefaultTimeout(7000)
    page.on('pageerror',console.error)
    const response = await page.goto('http://127.0.0.1:18765/')
    assert.equal(await page.title(),'MacKVM · iPhone / iPad'); assert.equal(await page.evaluate(()=>demo),true)
    await page.locator('#view').click()
    await page.waitForFunction(()=>document.querySelector('output').innerText==='lift')
    assert.equal(events[0].points.length,1)
    await page.click('#mode')
    await page.evaluate(()=>{
      padFrame([[0,1,2],[1,8000,5000]])
      padFrame([[1,8000,6000]])
      padFrame([])
    })
    await page.waitForFunction(()=>!busy)
    assert.deepEqual(events.slice(-3).map(e=>e.points), [[[0,1,2],[1,8000,5000]],[[1,8000,6000]],[]])
    await page.keyboard.press('Escape')
    await page.waitForFunction(()=>!busy)
    assert.equal(events.at(-1).key,'lift')
    console.log('Browser demo passed')
  } finally { await browser.close() }
})().catch(e=>{console.error(e);process.exitCode=1})
