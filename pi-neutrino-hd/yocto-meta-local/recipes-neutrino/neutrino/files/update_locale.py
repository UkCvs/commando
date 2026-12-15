import sys

p = sys.argv[1]
headers = {
    "EPGMenu.head": "EPG - Program Information",
    "EPGPlus.head": "Eventlist Overview (EPG Plus)",
    "apidselector.head": "Audio Selection",
    "channellist.head": "All Services",
    "colorthememenu.head": "Theme Selector",
    "flashupdate.head": "Software Update",
    "fontmenu.head": "Fontsize settings",
    "imageinfo.head": "Image Information",
    "keybindingmenu.head": "Keybinding Setup",
    "keychooser.head": "Setup new Key",
    "languagesetup.head": "Language Setup",
    "lcdmenu.head": "LCD Settings",
    "mainmenu.head": "Main Menu",
    "miscsettings.head": "Extended Settings",
    "moviebrowser.head": "Movie Browser",
    "movieplayer.head": "Movie Player",
    "nvodselector.head": "Select starting-time",
    "parentallock.head": "Enter PIN code",
    "scants.head": "Scan transponder",
    "streaminfo.head": "Stream-Information",
    "upnpbrowser.head": "UPnP Browser",
    "usermenu.head": "User menu ",
}
lines = open(p, encoding="utf-8", errors="replace").read().splitlines()
out = []
for l in lines:
    if " " in l and not l.startswith("#"):
        k, _ = l.split(" ", 1)
        if k in headers:
            out.append(f"{k} {headers[k]}")
            continue
    out.append(l)
open(p, "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
