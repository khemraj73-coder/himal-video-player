"""Generate the HIMAL app icon (512x512 PNG) used by AppImage/web packaging.

Design: deep charcoal rounded background, red Himalayan peaks, white play
triangle — matches the in-app dark theme with the red accent color.
"""
import os
from PIL import Image, ImageDraw

S = 512
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

# Background: rounded rectangle, dark charcoal
d.rounded_rectangle([8, 8, S - 8, S - 8], radius=96, fill=(24, 24, 28, 255))

# Himalayan peaks (red)
d.polygon([(36, 430), (190, 190), (344, 430)], fill=(229, 57, 51, 255))
d.polygon([(220, 430), (330, 250), (476, 430)], fill=(183, 28, 28, 255))
# Snow caps (white)
d.polygon([(190, 190), (158, 238), (178, 252), (194, 236), (208, 254), (224, 238)], fill=(255, 255, 255, 255))
d.polygon([(330, 250), (308, 288), (322, 298), (332, 286), (342, 300), (354, 286)], fill=(255, 255, 255, 255))

# Play triangle, bottom-left foreground
d.polygon([(96, 352), (96, 452), (186, 402)], fill=(255, 255, 255, 255))

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def save(im, rel):
    p = os.path.join(root, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    im.save(p)
    print("wrote", rel, im.size)

save(img, os.path.join("packaging", "himal-icon.png"))
save(img.resize((192, 192), Image.LANCZOS), os.path.join("web", "icons", "Icon-192.png"))
save(img.resize((512, 512), Image.LANCZOS), os.path.join("web", "icons", "Icon-512.png"))
save(img.resize((64, 64), Image.LANCZOS), os.path.join("web", "favicon.png"))
print("done")
