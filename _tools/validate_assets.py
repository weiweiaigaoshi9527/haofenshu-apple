# -*- coding: utf-8 -*-
import json
import os
import xml.etree.ElementTree as ET

root = r"D:\好分数\apple"
files = [
    r"HaoFenShu\Assets.xcassets\Contents.json",
    r"HaoFenShu\Assets.xcassets\AppIcon.appiconset\Contents.json",
    r"HaoFenShu\Assets.xcassets\AccentColor.colorset\Contents.json",
    r"HaoFenShu\Assets.xcassets\Logo.imageset\Contents.json",
]
for rel in files:
    with open(os.path.join(root, rel), encoding="utf-8") as f:
        json.load(f)
    print("JSON OK", rel)

ET.parse(os.path.join(root, r"HaoFenShu.xcodeproj\xcshareddata\xcschemes\HaoFenShu.xcscheme"))
print("Scheme XML OK")

text = open(os.path.join(root, r"HaoFenShu.xcodeproj\project.pbxproj"), encoding="utf-8").read()
print("pbxproj braces:", text.count("{"), text.count("}"), "parens:", text.count("("), text.count(")"))
