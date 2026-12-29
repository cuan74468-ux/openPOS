// Jalankan dari akar repo dengan node tool/check_landing.cjs.
// LANDING_CHROME dapat menunjuk Chromium lokal sebagai pengganti Chrome.
const { chromium } = require('playwright-core')
const { mkdirSync, readFileSync } = require('node:fs')
const { resolve } = require('node:path')
const { pathToFileURL } = require('node:url')
const assert = require('node:assert/strict')

const halaman = resolve('landing/index.html')
const WA = 'https://wa.me/6283160697880'
const tangkapan = ['01-kasir', '02-keranjang', '03-pembayaran', '03b-uang-pas', '04-struk', '05-laporan']
  .map(nama => 'tangkapan/' + nama + '.png')

const klaimTerlarang = [
  /\bkamera\b/i, /\bpindai/i, /\bscan\b/i, /\bKDS\b/i, /kitchen\s+display/i,
  /\bantrean\b/i, /\bantrian\b/i, /\blogin\b/i, /\bsinkron/i,
  /multi[-\s]?printer/i, /\bprinter ganda\b/i, /\bbilling\b/i,
  /\bdijamin\b/i, /\bpaling laku\b/i, /\bnomor\s*1\b/i, /\bsatu-satunya\b/i,
  /\bterlaris\b/i, /\bvarian\b/i, /\btopping\b/i, /\bmodifier\b/i,
  /semua merek printer|tanpa error|unduh|gratis|pembelian segera|belum (bisa|aktif)/i,
  /dua outlet|2 outlet|30 hari|pembaruan 1 tahun/i,
  /solusi|revolusioner|tingkatkan efisiensi|tanpa ribet|tak terbayangkan|sempurna|kelas dunia/i,
  /lengkap dan powerful|untuk usaha Anda yang semakin maju|memudahkan Anda|hadir untuk/i,
  /siap membantu|yang pasti|tidak perlu repot|seamless|ultimate|one-stop/i,
  /\b(SHA(?:-?256)?|keystore|skema|basis data|database|repositori|repo|commit|MIT|Flutter|SQLite|Drift|API|APK|tanda tangan|bertanda tangan|ditandatangani|minSdk|JSON|ZIP|backend|server|build|GitHub)\b/i,
]

async function periksaMerek(page, src) {
  const image = page.locator('.merek img')
  const brand = JSON.parse(readFileSync('assets/brand/identity.json','utf8')).name
  assert.ok((await page.title()).includes(brand))
  assert.equal(await image.getAttribute('alt'), brand)
  assert.equal(await image.getAttribute('src'), src)
  await image.evaluate(e => e.decode())
  assert.ok(await image.evaluate(e => e.naturalWidth >= 600 && e.clientWidth >= 105))
  assert.doesNotMatch(await page.locator('body').innerText(), /BAKSO[ -]LEN[ -]POS/i)
}

async function periksaUkuran(browser, width, height, harga) {
  const page = await browser.newPage({ viewport: { width, height }, offline: true })
  const galat = []
  page.on('request', r => {
    if (!r.url().startsWith('file:')) galat.push(r.url())
  })
  page.on('pageerror', e => galat.push(e.message))
  await page.goto(pathToFileURL(halaman).href)
  await page.evaluate(async () => {
    // Muat juga gambar di bawah layar sebelum mengambil bukti halaman penuh.
    for (const gambar of document.images) gambar.loading = 'eager'
    await Promise.all([...document.images].map(i => i.decode()))
    await document.fonts.ready
  })
  await periksaMerek(page, 'wordmark.png')
  const hasil = await page.evaluate(() => {
    const semua = s => [...document.querySelectorAll(s)]
    const teks = e => e.textContent.replace(/\s+/g, ' ').trim()
    const salinan = document.body.cloneNode(true)
    salinan.querySelectorAll('script,style').forEach(e => e.remove())
    const terlihat = e => {
      const r = e.getBoundingClientRect()
      return r.top >= 0 && r.bottom <= innerHeight && r.width > 0 && r.height > 0
    }
    return {
      lebar: document.documentElement.scrollWidth,
      bahasa: document.documentElement.lang,
      bagian: semua('main > section').map(e => e.id),
      teks: teks(salinan),
      judul: teks(document.querySelector('h1')),
      hero: teks(document.querySelector('#beranda')),
      hargaTerlihat: terlihat(document.querySelector('#nominal')) && terlihat(document.querySelector('#beranda .beli')),
      paket: semua('[data-paket]').map(e => e.dataset.paket),
      jumlahIsi: semua('#harga li').length,
      fitur: semua('#fitur li').length,
      masalah: semua('#masalah p').length,
      harga: teks(document.querySelector('#harga .harga')),
      tombol: semua('button').filter(e => /beli/i.test(teks(e))).map(e => ({
        label: teks(e), area: e.closest('section,header')?.id || 'header',
        mati: e.disabled && e.type === 'button' && !e.closest('a,form') && !e.onclick && !e.hasAttribute('formaction'),
      })),
      checkout: semua('form, [data-checkout], iframe, [download], a[data-beli]').length,
      tautan: semua('a[href]').map(e => e.getAttribute('href')),
      luar: semua('[src],[srcset],link[href]').filter(e =>
        /(?:https?:)?\/\//i.test(e.getAttribute('src') || e.getAttribute('srcset') || e.getAttribute('href'))).length,
      galeri: semua('.galeri img').map(e => e.getAttribute('src')),
      caption: semua('figcaption').map(e => teks(e) && e.clientHeight <= parseFloat(getComputedStyle(e).lineHeight) + 1),
      pertanyaan: semua('#faq summary').map(teks),
      kontak: teks(document.querySelector('footer')),
    }
  })

  assert.equal(hasil.lebar, width, 'tidak boleh meluap horizontal')
  assert.equal(hasil.bahasa, 'id')
  assert.deepEqual(hasil.bagian, ['beranda', 'masalah', 'fitur', 'aplikasi', 'harga', 'faq'])
  assert.equal(hasil.judul, 'Catat penjualan. Pantau stok.')
  assert.match(hasil.hero, /Aplikasi kasir Android untuk UMKM.*Hitung kembalian.*Transaksi tetap berjalan tanpa internet\./i)
  assert.ok(hasil.hero.includes(harga + ' sekali bayar. Tanpa langganan bulanan.'))
  assert.equal(hasil.hargaTerlihat, true, 'harga dan tombol harus terlihat tanpa menggulir')
  assert.equal(hasil.masalah, 3)
  assert.equal(hasil.fitur, 9)
  assert.deepEqual(hasil.galeri, tangkapan)
  assert.deepEqual(hasil.caption, tangkapan.map(() => true), 'enam keterangan gambar satu baris')
  assert.equal(hasil.luar, 0)
  assert.deepEqual(hasil.tautan, ['pembaruan/', ...tangkapan, 'pembaruan/', 'pembaruan/#impor', WA, 'pembaruan/', WA], 'gambar, Pusat Bantuan, pembaruan dan kontak resmi')
  assert.deepEqual(hasil.paket, ['bayo-kasir'])
  assert.equal(hasil.jumlahIsi, 6)
  assert.match(await page.locator('#harga ul').innerText(), /Bantuan penggunaan lewat WhatsApp\s+Perbaikan dan pembaruan aplikasi secara berkala/)
  assert.equal(await page.getByRole('link', { name: 'Pusat Bantuan Bayo Kasir', includeHidden: true }).getAttribute('href'), WA)
  assert.equal(hasil.harga, harga)
  assert.deepEqual(hasil.teks.match(/Rp[\d.]+/g), Array(5).fill(harga))
  assert.deepEqual(hasil.tombol, [
    { label: 'Beli', area: 'header', mati: true },
    { label: 'Beli — ' + harga, area: 'beranda', mati: true },
    { label: 'Beli — ' + harga, area: 'harga', mati: true },
  ])
  assert.equal(hasil.checkout, 0)
  assert.match(await page.title(), /Aplikasi kasir Android untuk UMKM/)
  assert.doesNotMatch(hasil.teks, /kasir warung untuk android/i)
  assert.equal((hasil.teks.match(/Penjualan belum dibuka/g)||[]).length,2)
  assert.match(hasil.hero, /Penjualan belum dibuka/)
  assert.match(hasil.hero, /Coba atau perbarui Bayo Kasir/)
  assert.equal(await page.locator('.panduan').getAttribute('href'), 'pembaruan/')
  assert.match(hasil.teks, /Excel atau CSV/)
  assert.match(hasil.teks, /Pastikan dana masuk/)
  assert.match(hasil.teks, /Setiap HP menyimpan data sendiri/)
  for (const pola of klaimTerlarang) assert.doesNotMatch(hasil.teks, pola)
  assert.deepEqual(hasil.pertanyaan, ['Apa saja yang bisa dipakai tanpa internet?', 'Apakah ada biaya bulanan?', 'Sudah punya daftar produk di Excel?', 'Bagaimana kalau saya butuh bantuan?', 'Bagaimana jika saya ganti HP?',
    'Apakah laporan semua cabang otomatis digabung?', 'Versi Android apa yang diperlukan?'])
  assert.match(hasil.kontak, /^Linggau AI Studio Pembaruan Bayo Kasir 1\.8\.7 WhatsApp 0831-6069-7880$/)
  await page.screenshot({ path: 'bukti-landing/' + width + '.png', fullPage: true })

  for (const [i, gambar] of tangkapan.entries()) {
    await page.locator('.galeri a').nth(i).click()
    const foto = page.locator('dialog[open] img')
    await foto.evaluate(e => e.decode())
    assert.ok((await foto.getAttribute('src')).endsWith('/' + gambar))
    if (i % 2) await page.keyboard.press('Escape')
    else await page.getByRole('button', { name: 'Tutup gambar' }).click()
    assert.equal(await page.locator('dialog').isVisible(), false)
  }
  for (const item of await page.locator('details').all()) {
    await item.locator('summary').click()
    const jawaban = item.locator('p')
    assert.ok(await jawaban.isVisible())
    assert.ok(await jawaban.evaluate(e => e.scrollHeight - parseFloat(getComputedStyle(e).paddingBottom) <=
      5 * parseFloat(getComputedStyle(e).lineHeight) + 1), 'jawaban ringkas pada layar kecil')
  }
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width)
  assert.deepEqual(galat, [], 'tanpa jaringan dan tanpa galat JavaScript')
  console.log(width, 'OK', harga, '· 6 gambar · 3 tombol Beli nonaktif ·', hasil.pertanyaan.length, 'jawaban')
  await page.close()
}

async function periksaPembaruan(browser, width, height) {
  const page = await browser.newPage({ viewport: {width, height}, offline: true })
  const sumberLuar = []
  page.on('request', req => {
    if (!req.url().startsWith('file:')) sumberLuar.push(req.url())
  })
  await page.goto(pathToFileURL(resolve('landing/pembaruan/index.html')).href)
  await periksaMerek(page, '../wordmark.png')
  const rilis = 'https://github.com/cuan74468-ux/openPOS/releases/'
  assert.deepEqual(await page.locator('a').evaluateAll(links => links.map(a => a.getAttribute('href'))),
    ['../', rilis + 'download/v1.8.7/Bayo-Kasir.apk', 'Templat-Produk-Bayo-Kasir.xlsx', 'Templat-Produk-Bayo-Kasir.csv', rilis + 'tag/v1.8.7', '../'])
  assert.equal(await page.locator('script, form, iframe, button, [data-checkout]').count(), 0)
  assert.match(await page.locator('body').innerText(), /Jangan hapus aplikasi lama/)
  const isi = await page.locator('body').innerText()
  for (const teks of ['Impor produk massal', 'Ubah harga massal', '15000', 'Ganti stok produk lama', 'Pembaruan aplikasi', 'Cek otomatis', 'Periksa pembaruan', 'Perbarui sekarang', '1.8.4 atau versi sebelumnya', 'Profil toko', 'Atur nama dan logo struk', 'Pilih logo', 'Simpan profil', 'Bagikan PDF', 'Fitur usaha', 'Pintasan', 'Atur fitur', 'Keranjang', 'Bayar', 'cadangan ZIP', 'Penjualan belum dibuka']) {
    assert.ok(isi.includes(teks), teks)
  }
  assert.ok(isi.includes('Sudah memakai versi 1.8.5 atau 1.8.6?'))
  assert.ok(await page.locator('#berkas').isVisible())
  assert.equal(await page.locator('#impor').count(), 1)
  for (const suffix of ['xlsx', 'csv']) {
    const file = 'Templat-Produk-Bayo-Kasir.' + suffix
    assert.ok(await page.locator('a[download][href="' + file + '"]').isVisible())
    const data = readFileSync('landing/pembaruan/' + file)
    if (suffix === 'xlsx') assert.equal(data.readUInt32LE(0), 0x04034b50)
    else assert.equal(data.toString('utf8').trim(), 'SKU,Nama,Harga jual,Kategori,Stok,Harga beli,Barcode,Satuan')
  }
  await page.locator('summary').click()
  assert.equal(await page.locator('code').innerText(), '67d0dae240a98b90a1dd0b19fc8afad813048405ebcb7b2b214da2125022e57a')
  assert.ok((await page.locator('details').innerText()).includes('95.445.728 byte'))
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width)
  assert.deepEqual(sumberLuar, [])
  await page.screenshot({path: 'bukti-landing/pembaruan-' + width + '.png', fullPage: true})
  await page.close()
  console.log(width, 'Pembaruan Bayo Kasir 1.8.7 OK')
}

async function periksa() {
  const html = readFileSync(halaman, 'utf8')
  const nominal = html.match(/Rp[\d.]+/g) || []
  assert.equal(nominal.length, 1, 'angka harga hanya ditulis sekali')
  assert.match(nominal[0], /^Rp[1-9]\d{0,2}(?:\.\d{3})+$/)
  assert.equal(nominal[0], 'Rp149.000', 'harga paket sekali bayar')
  for (const file of ['README.md', 'docs/register-blp.md']) {
    assert.ok(readFileSync(file, 'utf8').includes(nominal[0] + ' sekali bayar'), 'harga berbeda di ' + file)
  }
  assert.doesNotMatch(html, /github\.com|\.apk\b|mayar|lynk\.id|@import|url\(\s*['"]?\s*(https?:)?\/\//i)
  const browser = await chromium.launch(process.env.LANDING_CHROME
    ? { executablePath: process.env.LANDING_CHROME }
    : { channel: 'chrome' })
  try {
    mkdirSync('bukti-landing', { recursive: true })
    for (const [width, height] of [[360, 800], [412, 892], [768, 1024], [1366, 900]]) {
      await periksaUkuran(browser, width, height, nominal[0])
      await periksaPembaruan(browser, width, height)
    }
  } finally {
    await browser.close()
  }
}
periksa().catch(error => { console.error(error); process.exitCode = 1 })
