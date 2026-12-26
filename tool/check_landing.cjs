// Memeriksa landing BAKSO LEN POS di 360, 768 dan 1366 piksel tanpa jaringan:
// tata letak, gambar lokal termuat, satu tautan APK, paket harga, tombol Beli
// nonaktif, klaim yang dilarang, jargon di teks jualan, dan kredit lisensi.
//
// Jalankan dari akar repo:  node tool/check_landing.cjs
// Chrome dicari lewat channel 'chrome'; set LANDING_CHROME=/path/ke/chromium
// untuk memakai peramban lain yang sudah terpasang.
const { chromium } = require('playwright-core')
const { mkdirSync } = require('node:fs')
const { resolve } = require('node:path')
const { pathToFileURL } = require('node:url')
const assert = require('node:assert/strict')

// Satu-satunya tautan .apk di halaman: lampiran APK resmi di Release terbaru.
const UNDUHAN = '/releases/latest/download/BAKSO-LEN-POS.apk'
const REPO = 'https://github.com/cuan74468-ux/openPOS'
const RILIS = REPO + '/releases'
const WA = 'https://wa.me/6283160697880'

const JARINGAN_TERLARANG = [
  /\bkamera\b/i, /\bpindai/i, /\bscan\b/i, /\bKDS\b/i, /kitchen\s+display/i,
  /\bantrean\b/i, /\bantrian\b/i, /\blogin\b/i, /\bsinkron/i,
  /multi[-\s]?printer/i, /\bprinter ganda\b/i, /\bbilling\b/i,
  /\bdijamin\b/i, /\bpaling laku\b/i, /\bnomor\s*1\b/i, /\bsatu-satunya\b/i,
  /\bterlaris\b/i, /\bvarian\b/i, /\btopping\b/i, /\bmodifier\b/i,
]
// Istilah teknis hanya boleh di catatan kecil paling bawah (data-jargon-ok).
// "internet" tidak lagi di daftar ini: halaman 1.8.0 menjual dengan bahasa
// warung ("jalan tanpa internet", "tidak minta izin internet"), jadi kata itu
// bagian dari teks jualan. Istilah teknis lain tetap diperiksa.
const JARGON = /\b(SHA-?256|keystore|skema|basis data|database|repositori|repo|commit|MIT|Flutter|SQLite|Drift|API|APK|tanda tangan|ditandatangani|minSdk|JSON|CSV|ZIP|backend|server)\b/i

async function periksa() {
  const browser = await chromium.launch(
    process.env.LANDING_CHROME
      ? { executablePath: process.env.LANDING_CHROME }
      : { channel: 'chrome' })
  const disaring = []
  try {
    mkdirSync('bukti-landing', { recursive: true })
    for (const [width, height] of [[360, 800], [768, 1024], [1366, 900]]) {
      const page = await browser.newPage({ viewport: { width, height }, offline: true })
      page.on('request', r => {
        const u = r.url()
        if (!u.startsWith('file:') && !u.startsWith('data:')) disaring.push(u)
      })
      page.on('pageerror', e => { throw e })
      await page.goto(pathToFileURL(resolve('landing/index.html')).href)
      await page.evaluate(async () => {
        for (let y = 0; y <= document.body.scrollHeight; y += 500) {
          scrollTo(0, y)
          await new Promise(r => setTimeout(r, 40))
        }
        scrollTo(0, 0)
        await Promise.all([...document.images].map(i => i.complete
          ? Promise.resolve()
          : new Promise(r => { i.onload = r; i.onerror = r })))
        if (document.fonts && document.fonts.ready) await document.fonts.ready
      })
      const hasil = await page.evaluate(({ UNDUHAN, REPO, RILIS, WA }) => {
        const rapikan = s => s.replace(/\u00a0/g, ' ').replace(/\s+/g, ' ').trim()
        const salinan = document.body.cloneNode(true)
        salinan.querySelectorAll('script,style,noscript,template').forEach(e => e.remove())
        const teks = rapikan(salinan.textContent)

        const main = document.querySelector('main')
        let teksJualan = ''
        const jalan = document.createTreeWalker(main, NodeFilter.SHOW_TEXT)
        for (let n = jalan.nextNode(); n; n = jalan.nextNode()) {
          if (n.parentElement && n.parentElement.closest('[data-jargon-ok]')) continue
          teksJualan += ' ' + n.nodeValue
        }
        teksJualan = rapikan(teksJualan)

        const gambar = [...document.images]
        const galeri = [...document.querySelectorAll('.galeri img')]
        const tautan = [...document.querySelectorAll('a[href]')].map(a => a.getAttribute('href'))
        const apk = tautan.filter(h => /\.apk(\?|#|$)/i.test(h))
        const buildGratis = tautan.filter(h => h === RILIS || h === RILIS + '/')

        const luar = tautan.filter(h => !(
          h.startsWith('#') || h === REPO || h.startsWith(REPO + '/') || h === WA))
        const asetLuar = [...document.querySelectorAll('[src],[srcset],link[href],script[src],iframe,#x')]
          .filter(e => {
            const u = e.getAttribute('src') || e.getAttribute('srcset') || (e.tagName === 'LINK' ? e.getAttribute('href') : '')
            return u && !/^favicon\.png$/.test(u) && /^(https?:)?\/\//i.test(u)
          }).length
        const gayaLuar = [...document.querySelectorAll('style')]
          .some(s => /url\(\s*['"]?\s*(https?:)?\/\//i.test(s.textContent) || /@import/i.test(s.textContent))

        const kartu = [...document.querySelectorAll('[data-paket]')].map(k => ({
          paket: k.getAttribute('data-paket'), isi: rapikan(k.textContent),
        }))
        const tombolBeli = [...document.querySelectorAll('button[data-beli]')].map(b => ({
          mati: b.disabled === true,
          label: rapikan(b.textContent),
          dalamTautan: !!b.closest('a'),
          onclick: b.hasAttribute('onclick') || b.hasAttribute('formaction'),
          harga: b.getAttribute('data-beli'),
        }))
        const tautanBeli = document.querySelectorAll('a[data-beli], [data-checkout], form[action]').length
        const urutan = ['beranda', 'fitur', 'aplikasi', 'harga', 'kertas', 'bayar', 'faq']
        const simpul = urutan.map(id => document.getElementById(id))
        const urutanBenar = simpul.every(Boolean) && simpul.every((n, i) =>
          i === 0 || (simpul[i - 1].compareDocumentPosition(n) & Node.DOCUMENT_POSITION_FOLLOWING) !== 0)
        const kepala = document.querySelector('header')
        const judul = [...document.querySelectorAll('main h2')].map(h => rapikan(h.textContent))

        return {
          content: document.documentElement.scrollWidth,
          lebar: innerWidth,
          bahasa: document.documentElement.lang,
          gambar: gambar.length,
          gambarRusak: gambar.filter(i => !(i.complete && i.naturalWidth > 0)).map(i => i.getAttribute('src')),
          galeri: galeri.length,
          galeriLokal: galeri.every(i => (i.getAttribute('src') || '').startsWith('tangkapan/')),
          apkJumlah: apk.length,
          apkJelas: apk.length === 1 && apk[0].endsWith(UNDUHAN),
          buildGratis: buildGratis.length,
          tautanAsing: luar,
          asetLuar,
          gayaLuar,
          kartu,
          tombolBeli,
          tautanBeli,
          urutanBenar,
          faq: document.querySelectorAll('#faq details').length,
          kepalaAda: !!kepala && !!kepala.querySelector(`a[href="${RILIS}"]`) &&
            !!kepala.querySelector('a[href="#harga"]'),
          judul,
          teks,
          teksJualan,
        }
      }, { UNDUHAN, REPO, RILIS, WA })

      const terlarang = JARINGAN_TERLARANG.filter(r => r.test(hasil.teks)).map(String)
      const jargon = [...new Set((hasil.teksJualan.match(new RegExp(JARGON.source, 'gi')) || []))]
      const label = {
        lebar: hasil.lebar, content: hasil.content, bahasa: hasil.bahasa,
        gambar: hasil.gambar, gambarRusak: hasil.gambarRusak,
        galeri: hasil.galeri, galeriLokal: hasil.galeriLokal,
        apkJumlah: hasil.apkJumlah, apkJelas: hasil.apkJelas, buildGratis: hasil.buildGratis,
        tautanAsing: hasil.tautanAsing, asetLuar: hasil.asetLuar, gayaLuar: hasil.gayaLuar,
        paket: hasil.kartu.map(k => k.paket), tombolBeli: hasil.tombolBeli.map(b => b.label),
        faq: hasil.faq, kepalaAda: hasil.kepalaAda, terlarang, jargon,
      }
      console.log(width, JSON.stringify(label))
      await page.screenshot({ path: 'bukti-landing/' + width + '.png', fullPage: true })
      await page.close()

      // Tata letak
      assert.equal(hasil.content, width, 'tidak boleh meluap horizontal')
      assert.equal(hasil.bahasa, 'id')
      assert.equal(hasil.kepalaAda, true, 'header wajib punya tautan unduh GitHub dan CTA Beli')
      assert.equal(hasil.urutanBenar, true, 'urutan bagian: hero, galeri, spesifikasi, harga, kertas, bayar, FAQ')
      // Gambar asli lokal
      assert.ok(hasil.gambar >= 6, 'minimal 6 gambar termuat')
      assert.deepEqual(hasil.gambarRusak, [], 'semua gambar wajib termuat')
      assert.ok(hasil.galeri >= 5 && hasil.galeri <= 6, 'galeri 5-6 tangkapan layar asli')
      assert.equal(hasil.galeriLokal, true, 'tangkapan layar dari landing/tangkapan/')
      assert.equal(hasil.asetLuar, 0, 'tidak ada aset dari internet')
      // gayaLuar is a boolean (any style with an @import or an http URL).
      assert.equal(hasil.gayaLuar, false, 'CSS tanpa impor/URL internet')
      assert.deepEqual(disaring, [], 'halaman utuh tanpa jaringan')
      // Unduhan: tepat satu .apk, build gratis GitHub tertaut
      assert.equal(hasil.apkJumlah, 1)
      assert.equal(hasil.apkJelas, true, 'satu-satunya .apk = ' + UNDUHAN)
      assert.ok(hasil.buildGratis >= 1, 'tautan build gratis GitHub Releases wajib ada')
      assert.deepEqual(hasil.tautanAsing, [], 'tautan hanya ke GitHub resmi, WhatsApp, atau anchor')
      // Paket harga (Bagian 18.3 / 19.5)
      assert.deepEqual(hasil.kartu.map(k => k.paket), ['gratis', 'early-bird', 'normal', 'dua-outlet'])
      const [gratis, early, normal, outlet] = hasil.kartu.map(k => k.isi)
      assert.match(gratis, /Rp0\b/); assert.match(gratis, /Unduh gratis/)
      assert.match(early, /Rp29\.000/); assert.match(early, /30 hari/)
      assert.match(normal, /Rp49\.000/); assert.match(normal, /pembaruan 1 tahun/i)
      assert.match(outlet, /Rp79\.000/); assert.match(outlet, /2 outlet/i)
      assert.match(hasil.teks, /Rp100[–-]300 ribu per bulan/)
      assert.match(hasil.teks, /Rp1,2[–-]3,6 juta/)
      // Tombol Beli nonaktif sampai uji Rp1.000 lulus (R17)
      assert.equal(hasil.tombolBeli.length, 3, 'tiga tombol Beli untuk paket berbayar')
      for (const b of hasil.tombolBeli) {
        assert.equal(b.mati, true, 'tombol Beli wajib nonaktif')
        assert.equal(b.label, 'Pembelian segera dibuka')
        assert.equal(b.dalamTautan, false)
        assert.equal(b.onclick, false)
      }
      assert.deepEqual(hasil.tombolBeli.map(b => b.harga), ['29', '49', '79'])
      assert.equal(hasil.tautanBeli, 0, 'tidak ada tautan checkout/pembayaran')
      assert.ok((hasil.teks.match(/Pembelian segera dibuka/g) || []).length >= 4)
      // Klaim & kejujuran
      assert.deepEqual(terlarang, [], 'tidak ada klaim fitur ditunda/terlarang')
      assert.deepEqual(jargon, [], 'tanpa jargon teknis di teks jualan')
      assert.ok(hasil.judul.includes('Kenapa harus ganti kertas?') && hasil.judul.includes('Kenapa harus bayar?'))
      assert.ok(hasil.faq >= 5 && hasil.faq <= 7, 'FAQ 5-7')
      // Angka, kredit, lisensi
      assert.match(hasil.teks, /1\.8\.0\+19/)
      assert.match(hasil.teks, /Linggau AI Studio/)
      assert.match(hasil.teks, /lisensi MIT/i)
      assert.match(hasil.teks, /hak cipta/i)
    }
  } finally {
    await browser.close()
  }
}
periksa().catch(error => { console.error(error); process.exitCode = 1 })
