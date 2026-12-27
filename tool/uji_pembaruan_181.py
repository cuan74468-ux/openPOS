"""Exercise publicly downloaded, signed APKs in a disposable Android emulator."""
from pathlib import Path
import re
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


def locate(text, tap=False, scroll=False, attempts=10):
    items = []
    for n in range(attempts):
        items = views()
        for label,(x,y,r,b) in items:
            if text.lower() in label.lower() and r>x and b>y:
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


def run():
    shell("input","keyevent","KEYCODE_WAKEUP")
    shell("wm","dismiss-keyguard")
    shell("svc","power","stayon","true")
    shell("wm","size","1080x2280")
    shell("wm","density","480")
    shell("settings","put","system","font_scale","1.0")
    install("old.apk")
    started=version(19,"1.8.0")
    launch()
    locate("Coba toko latihan",tap=True,scroll=True)
    locate("Buka toko latihan",tap=True,scroll=True)
    locate("Nanti saja",tap=True)
    locate("Warung Musi")
    locate("Mi ayam")
    screenshot("01-sebelum")
    shell("am","force-stop",pkg)
    install("new.apk",upgrade=True)
    assert version(20,"1.8.1")==started
    launch()
    locate("Warung Musi")
    locate("Mi ayam")
    screenshot("02-sesudah")
    shell("settings","put","system","font_scale","1.5")
    time.sleep(3)
    shell("am","force-stop",pkg)
    launch()
    locate("Warung Musi")
    a=locate("Mi ayam")
    b=locate("Pempek lenjer")
    assert abs(a[0]-b[0])>280,(a,b)
    screenshot("03-kasir-360dp-150persen")
    locate("Mi ayam",tap=True)
    locate("Keranjang (1)")
    screenshot("04-keranjang")
    print("PASS update in place, shop and catalog preserved, two columns at 360dp, sale cart",flush=True)


try:
    run()
except Exception:
    screenshot("error")
    raise
