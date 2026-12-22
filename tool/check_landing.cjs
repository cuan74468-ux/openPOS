// Use a measured viewport, independent of Chrome's minimum window size.
const { chromium } = require('playwright-core')
const { mkdirSync } = require('node:fs')
const { resolve } = require('node:path')
const { pathToFileURL } = require('node:url')
const assert = require('node:assert/strict')

// The one audience-facing download: the signed APK attached to the release.
const unduhan = '/releases/latest/download/BAKSO-LEN-POS.apk'

async function check() {
  const browser = await chromium.launch({ channel: 'chrome' })
  try {
    mkdirSync('bukti-landing', { recursive: true })
    for (const [width, height] of [[360, 800], [768, 1024], [1366, 900]]) {
      const page = await browser.newPage({ viewport: { width, height }, offline: true })
      await page.goto(pathToFileURL(resolve('landing/index.html')).href)
      const result = await page.evaluate(unduhan => ({
        content: document.documentElement.scrollWidth,
        images: [...document.images].every(i => i.naturalWidth > 0),
        apk: [...document.querySelectorAll('a[href*=".apk"]')].length,
        apkLangsung: [...document.querySelectorAll('a[href*=".apk"]')].every(a => a.href.endsWith(unduhan))
      }), unduhan)
      console.log(width, result)
      await page.screenshot({ path: 'bukti-landing/' + width + '.png', fullPage: true })
      assert.deepEqual(result, { content: width, images: true, apk: 1, apkLangsung: true })
      await page.close()
    }
  } finally {
    await browser.close()
  }
}
check().catch(error => { console.error(error); process.exitCode = 1 })
