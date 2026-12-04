"""Draw the original two-colour river prints at double resolution for Godot."""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "game/art"
CREAM, SUN, SKY, FAR, MIDDLE, DARK, LIGHT = (
    "#f2ddb0", "#e4a453", "#c5d5ba", "#92ada0", "#527f78", "#245a59", "#b9d1ba"
)


def print_scene(name, width, height, horizon, bridge=False, cover=False):
    rng = random.Random(name)
    scale = 2
    img = Image.new("RGB", (width * scale, height * scale), SKY)
    pen = ImageDraw.Draw(img)

    def xy(points):
        return [(round(x * scale), round(y * scale)) for x, y in points]

    def polygon(points, color):
        pen.polygon(xy(points), fill=color)

    def line(points, color, weight=1):
        pen.line(xy(points), fill=color, width=max(1, round(weight * scale)))

    def box(x, y, w, h, color):
        polygon([(x,y), (x+w,y), (x+w,y+h), (x,y+h)],color)

    def oval(x, y, rx, ry, color):
        pen.ellipse(xy([(x-rx,y-ry),(x+rx,y+ry)]), fill=color)

    sun_x = width * (0.72 if cover else 0.79)
    oval(sun_x, horizon * .43, horizon * .27, horizon * .27, "#f5cb79")
    for _ in range(int(width * .36)):
        x, y = rng.randrange(width), rng.randrange(int(horizon*.88))
        line([(x,y),(x+rng.randint(2,26),y)], "#d8dfc2", .7)
    for x in range(-18, width+20, 19):
        h = rng.randint(8,24)
        box(x,horizon-h,18,h,FAR)
        polygon([(x-2,horizon-h),(x+8,horizon-h-7),(x+20,horizon-h)],FAR)
    # Riverfront warehouses and arched fortress gate.
    start = int(width*(.64 if bridge else .21))
    for j in range(5):
        x = start + j*36
        h = [26,35,29,25,32][j]
        box(x,horizon-h,32,h,MIDDLE)
        polygon([(x-3,horizon-h),(x+3,horizon-h-7),(x+28,horizon-h-7),(x+35,horizon-h)],DARK)
        for k in range(4):
            box(x+3+k*7,horizon-h+6,3,6,CREAM)
    if not bridge or cover:
        x = int(width*(.76 if cover else .63))
        box(x-41,horizon-38,82,38,"#e1ba7d")
        box(x-23,horizon-58,46,58,CREAM)
        polygon([(x-28,horizon-56),(x,horizon-74),(x+28,horizon-56)],DARK)
        oval(x,horizon-16,12,17,DARK)
        box(x-12,horizon-16,24,16,DARK)
        for side in (-1,1):
            box(x+side*32-4,horizon-44,8,44,CREAM)
        line([(x-21,horizon-48),(x+21,horizon-48)],MIDDLE,2)
    for x in range(-15,width+35,11):
        if start-20 < x < start+190 or abs(x-width*(.76 if cover else .63))<50:
            continue
        tree_h=rng.randrange(9,24)
        oval(x,horizon-5,tree_h*.45,tree_h,MIDDLE)
    box(0,horizon,width,height-horizon,"#609795")
    for row in range(horizon+2,height,3):
        for _ in range(width//17):
            x=rng.randrange(width)
            line([(x,row),(x+rng.randint(3,30),row)],rng.choice([LIGHT,MIDDLE,"#81aaa0"]),.75)
    if bridge:
        span = width * (.64 if cover else .82)
        y = horizon + 4
        for j in range(3):
            a=span*j/3
            b=span*(j+1)/3
            curve=[(a+(b-a)*t/40,y-3-26*math.sin(math.pi*t/40)) for t in range(41)]
            line(curve,DARK,4)
            for k in range(1,10):
                w=k/10
                xx=a+(b-a)*w
                line([(xx,y),(xx,y-3-26*math.sin(math.pi*w))],DARK,1.3)
            polygon([(a-5,y),(a+7,y),(a+4,y+19),(a-2,y+19)],DARK)
        line([(0,y),(span,y)],DARK,5)
        for j in range(8):
            x=span*j/8
            line([(x,y-2),(x,y-12),(x+4,y-12)],DARK,1.2)
    if cover:
        # Wooden postal skiff, seen in profile with one oar cutting the water.
        x, y = width*.53,height*.78
        for i in range(14):
            line([(x-128+i*4,y+16+i*1.7),(x+97-i*8,y+16+i*1.7)],LIGHT,1)
        polygon([(x-115,y-14),(x-68,y-2),(x+52,y-2),(x+109,y-27),(x+75,y+10),(x-65,y+13)],DARK)
        line([(x-110,y-12),(x-62,y),(x+55,y),(x+104,y-23)],CREAM,3)
        polygon([(x-50,y-3),(x-50,y-28),(x-15,y-28),(x-15,y-3)],SUN)
        line([(x-50,y-27),(x-32,y-14),(x-16,y-27)],DARK,2)
        oval(x+14,y-54,9,10,DARK)
        polygon([(x+7,y-45),(x+23,y-45),(x+32,y-16),(x+13,y-8),(x-2,y-18)],DARK)
        line([(x+17,y-30),(x-4,y-22),(x-13,y-27)],CREAM,4)
        line([(x-24,y-36),(x+54,y+31)],SUN,4)
        polygon([(x+42,y+23),(x+53,y+24),(x+74,y+43),(x+68,y+46)],SUN)
        for i in range(4):
            x=width*.22+i*19
            y=horizon*.42+7*math.sin(i)
            line([(x-6,y-2),(x,y+1),(x+6,y-3)],DARK,1.3)
    img = img.resize((width,height), Image.Resampling.LANCZOS)
    img.save(OUT / (name+".png"),optimize=True)


if __name__ == "__main__":
    print_scene("postal_print",595,385,189,bridge=True,cover=True)
    print_scene("bridge_bank",1280,152,124,bridge=True)
    print_scene("fort_bank",1280,152,124)
