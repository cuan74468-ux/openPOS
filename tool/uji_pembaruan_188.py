"""Exercise the signed candidate over the private 1.8.7 APK in a disposable Android emulator."""
from pathlib import Path
import re
import sys
import subprocess
import time
from xml.etree import ElementTree

pkg = "id.linggauai.kasirumkm"
activity = f"{pkg}/com.brandbuilder.openpos.MainActivity"
out = Path("evidence")
out.mkdir(exist_ok=True)


def adb(*args):
    return subprocess.check_output(["adb", *args], timeout=120).decode().strip()


def shell(*args):
    return adb("shell", *args)


def screenshot(name):
    png = subprocess.check_output(["adb", "exec-out", "screencap", "-p"], timeout=30)
    assert png.startswith(b"\x89PNG")
    (out / (name+".png")).write_bytes(png)
    print("Captured", name, flush=True)


def views():
    path = "/sdcard/openpos-view.xml"
    lines = []
    try:
        shell("rm", "-f", path)
        shell("uiautomator", "dump", path)
        data = shell("cat", path)
        for node in ElementTree.fromstring(data).iter("node"):
            label = " ".join((node.get(k,"") for k in ("text","content-desc"))).strip()
            if not label:
                continue
            bounds = tuple(map(int,re.findall(r"\d+", node.get("bounds",""))))
            if len(bounds)==4:
                lines.append((label,bounds))
    except (subprocess.CalledProcessError, ElementTree.ParseError):
        pass
    return lines


def locate(text, tap=False, scroll=False, attempts=7, exact=False):
    items = []
    for n in range(attempts):
        items = views()
        for label,(x,y,r,b) in items:
            if (label == text if exact else text.lower() in label.lower()) and r>x and b>y:
                if tap:
                    shell("input","tap",str((x+r)//2),str((y+b)//2))
                    time.sleep(1.5)
                print("Found",text,(x,y,r,b),flush=True)
                return (x,y,r,b)
        if scroll and n>=1:
            shell("input","swipe","510","1710","510","450","500")
        time.sleep(1)
    print("Visible", [s[:65] for s,_ in items][:22],flush=True)
    raise RuntimeError("Missing " + text)


def version(code,name):
    details=shell("dumpsys","package",pkg)
    assert f"versionCode={code} " in details and f"versionName={name}" in details
    print("Installed",pkg,name,code,flush=True)
    return re.search(r"firstInstallTime=([^\n]+)",details).group(1)


def launch():
    status=shell("am","start","-W","-n",activity)
    assert "Status: ok" in status, status
    time.sleep(4)
    assert shell("pidof",pkg)


def install(file, upgrade=False):
    result=adb("install",*(["-r"] if upgrade else []),file)
    print(file, result,flush=True)
    assert "Success" in result


def display(width, percent):
    shell("am", "force-stop", pkg)
    height = 2280 if width == 360 else 2676
    shell("wm", "size", f"{width*3}x{height}")
    shell("wm", "density", "480")
    shell("settings", "put", "system", "font_scale", str(percent/100))
    time.sleep(2)
    assert f"{width*3}x{height}" in shell("wm", "size")
    assert "480" in shell("wm", "density")
    scale = float(shell("settings", "get", "system", "font_scale"))
    assert scale == percent/100
    print(f"Display {width} dp, {height} px high, 480 dpi, font_scale={scale}")


def restart():
    shell("am", "force-stop", pkg)
    launch()


def upgrade(started):
    shell("am", "force-stop", pkg)
    install("new.apk", upgrade=True)
    assert version(27, "1.8.8") == started
    print("First install time unchanged", started)


def shop_features(title):
    _, top, _, bottom = locate(title)
    shell("input", "tap", "78", str((top + bottom)//2))
    time.sleep(1)
    locate("Bayo Kasir")
    screenshot("menu-bayo")
    locate("Fitur usaha", tap=True)
    locate("Varian & toping")
    locate("Riwayat cetak")
    locate("Belum ada voucher")


def catalog():
    install("old.apk")
    started=version(26,"1.8.7")
    launch()
    locate("Coba toko latihan",tap=True,scroll=True)
    locate("Buka toko latihan",tap=True,scroll=True)
    # Panduan toko latihan dapat sudah ditutup.
    for _ in range(5):
        if any("Nanti saja" in label for label,_ in views()):
            locate("Nanti saja", tap=True)
            break
        time.sleep(1)
    locate("Warung Musi")
    locate("Mi ayam")
    locate("Pempek lenjer")
    screenshot("01-latihan-187")
    upgrade(started)
    for width,percent in [(360,100),(360,200),(412,100),(412,200)]:
        display(width, percent)
        launch()
        locate("Warung Musi")
        locate("Tampilan: grid")
        a=locate("Mi ayam")
        b=locate("Pempek lenjer")
        assert b[0]-a[0]>280 and abs(a[1]-b[1])<95,(a,b)
        screenshot(f"02-grid-{width}dp-{percent}")
    display(360,100)
    launch()
    locate("Tampilan: grid",tap=True)
    locate("Tampilan: daftar")
    screenshot("03-daftar")
    restart()
    locate("Tampilan: daftar")
    a=locate("Mi ayam")
    b=locate("Pempek lenjer")
    assert abs(a[0]-b[0])<100 and b[1]>a[1],(a,b)
    screenshot("04-daftar-dibuka-ulang")
    locate("Tampilan: daftar",tap=True)
    locate("Tampilan: grid")
    locate("Mi ayam",tap=True)
    locate("Keranjang (1)", tap=True)
    locate("Info pesanan")
    locate("Bayar")
    locate("Mi ayam")
    screenshot("05-keranjang")
    locate("Rincian", tap=True)
    locate("Rincian pembayaran")
    locate("Subtotal")
    screenshot("05-rincian")
    shell("input","keyevent","KEYCODE_BACK")
    time.sleep(1)
    locate("Info pesanan")
    shell("input","keyevent","KEYCODE_BACK")
    time.sleep(1)
    locate("Keranjang (1)")
    locate("Keranjang (1)",tap=True)
    locate("Bayar",tap=True)
    locate("Uang Pas",tap=True)
    for _ in range(6):
        button=next((bounds for label,bounds in views() if label.strip().startswith("Terima")),None)
        if button:
            x,y,r,b=button
            shell("input","tap",str((x+r)//2),str((y+b)//2))
            break
    locate("Struk")
    locate("Warung Musi")
    def check_receipt():
        labels=[s for s,_ in views()]
        assert labels and not any("BAKSO LEN POS" in s or "Bayo Kasir" in s or "Nama usaha:" in s for s in labels),labels
    check_receipt()
    screenshot("05-struk-toko")
    shell("input","swipe","510","1650","510","360","500")
    time.sleep(2)
    check_receipt()
    screenshot("05-struk-bawah")
    locate("Transaksi baru",tap=True)
    shop_features("Warung Musi")
    locate("Pintasan")
    screenshot("06-fitur-latihan")
    locate("Atur fitur",tap=True)
    locate("Pelanggan dan pesanan")
    screenshot("06-sakelar")
    locate("Pintasan",tap=True)
    locate("Bahan & resep")
    for i,menu,check in [
            (7,"Bahan & resep","Tambah bahan"),
            (1,"Varian & toping","Pilih produk"),
            (2,"Foto produk","dari galeri"),
            (3,"Voucher belanja","Tambah potongan"),
            (4,"Riwayat cetak","Pilih transaksi"),
            (5,"Catat produksi","punya resep"),
            (6,"Catat susut","rusak atau terbuang")]:
        locate(menu,tap=True,scroll=True)
        locate(check)
        screenshot(f"07-menu-{i}")
        shell("input","keyevent","KEYCODE_BACK")
        time.sleep(1)
    print("PASS upgrade, sample shop, 4 grids, persistent list, cart, shortcuts")


def setup(name, business):
    launch()
    locate("Siapkan usaha")
    if name=="WarungBaru":
        locate("Bayo Kasir")
        screenshot("siapkan-bayo")
    # Android reports an empty text field without a label on API 33.
    # It sits between the receipt note and the business type selector.
    _,_,_,note_bottom=locate("Nama usaha akan tampil")
    left,selector_top,right,_=locate("Jenis usaha")
    assert selector_top>note_bottom
    shell("input","tap",str((left+right)//2),str((note_bottom+selector_top)//2))
    time.sleep(1)
    shell("input","text",name)
    time.sleep(1)
    shell("input","keyevent","KEYCODE_ENTER")
    time.sleep(1)
    if "mInputShown=true" in shell("dumpsys","input_method"):
        shell("input","keyevent","KEYCODE_BACK")
    time.sleep(1)
    if business:
        locate("Warung makan",tap=True)
        locate(business,tap=True)
    locate(business or "Warung makan")
    screenshot(name+"-1-pilihan")
    locate("Lanjut ke kas awal",tap=True,scroll=True)
    locate("Kas harian")
    locate("Buka",tap=True,scroll=True,exact=True)
    locate("Ke kasir",tap=True,scroll=True)
    locate(name)


def updates(name):
    _,top,_,bottom=locate(name)
    shell('input','tap','78',str((top+bottom)//2))
    time.sleep(1)
    locate('Fitur usaha')
    locate('Toko, Perluas',tap=True,scroll=True)
    locate('Pengaturan',tap=True,scroll=True)
    screenshot('pengaturan-bayo')
    locate('Pembaruan aplikasi',tap=True,scroll=True)
    locate('Versi terpasang 1.8.8')
    locate('Periksa pembaruan',tap=True,attempts=10)
    locate('Belum ada pembaruan untuk versi ini.',attempts=12)
    screenshot('12-versi')
    locate('Cek otomatis',tap=True,scroll=True)
    time.sleep(1)
    def off():
        shell('uiautomator','dump','/sdcard/pos-settings.xml')
        nodes=ElementTree.fromstring(shell('cat','/sdcard/pos-settings.xml')).iter('node')
        assert any(n.get('checked')=='false' and n.get('checkable')=='true' for n in nodes)
    off()
    restart()
    _,top,_,bottom=locate(name)
    shell('input','tap','78',str((top+bottom)//2))
    time.sleep(1)
    locate('Toko, Perluas',tap=True,scroll=True)
    locate('Pengaturan',tap=True,scroll=True)
    locate('Pembaruan aplikasi',tap=True,scroll=True)
    locate('Cek otomatis',scroll=True)
    off()
    screenshot('13-cek-mati')
    print('PASS live release check and persistent automatic check opt-out')


def existing():
    name="WarungLama"
    install("old.apk")
    started=version(26,"1.8.7")
    setup(name,None)
    screenshot("08-warung-lama-187")
    upgrade(started)
    launch()
    locate(name)
    screenshot("09-warung-lama-188")
    shop_features(name)
    items=views()
    assert any("Stok" in label for label,_ in items),items
    assert not any("Mati" in label or "belum aktif" in label for label,_ in items),items
    screenshot("10-stok-tetap-aktif")
    locate("Bahan & resep",tap=True)
    locate("Tambah bahan")
    screenshot("11-resep-warung")
    print("PASS existing shop retained through upgrade with inventory on")
    restart()
    updates(name)


def fresh():
    install("new.apk")
    version(27, "1.8.8")
    for name,business in [("WarungBaru",None),("RumahMakan","Rumah makan dengan meja"),
                          ("KedaiKopi","Kedai kopi dan minuman")]:
        if business:
            # Only reset a disposable emulator created for the new-shop matrix.
            assert shell("getprop","ro.kernel.qemu")=="1"
            assert "Success" in shell("pm","clear",pkg)
        setup(name,business)
        shop_features(name)
        items=views()
        assert any("Stok" in label for label,_ in items),items
        assert any("Bahan & resep" in label for label,_ in items),items
        assert not any("Mati" in label or "belum aktif" in label for label,_ in items),items
        screenshot(name+"-2-pengaturan")
        locate("Bahan & resep",tap=True)
        locate("Tambah bahan")
        screenshot(name+"-3-resep")
    print("PASS food stall, restaurant and cafe presets")


def run():
    assert shell("getprop","ro.build.version.sdk")=="33"
    assert shell("getprop","ro.kernel.qemu")=="1"
    shell("input","keyevent","KEYCODE_WAKEUP")
    shell("wm","dismiss-keyguard")
    shell("svc","power","stayon","true")
    display(360,100)
    time.sleep(10)
    {"catalog":catalog,"existing":existing,"new":fresh}[sys.argv[1]]()


try:
    run()
except Exception:
    screenshot("error")
    print("Visible on emulator", views()[:36])
    raise
