# -*- coding: utf-8 -*-
"""iWy iPhone App UI preview mockups — faithful to the real SwiftUI views.

Renders 5 screens (Onboarding, Today, Trends, Watch, Profile) as PNGs using the
exact structure of the SwiftUI sources under App/iOS and Packages/DesignSystem,
with the IWyTheme palette. Chinese text uses Microsoft YaHei so glyphs render.
"""
from PIL import Image, ImageDraw, ImageFont
import os, random

OUT = r"D:\porjects\AI_Project\iwy\docs\preview"
os.makedirs(OUT, exist_ok=True)

# ---- IWyTheme palette (Theme.swift)
RECOVERY = (52, 199, 89)     # #34C759
CAUTION  = (255, 159, 10)    # #FF9F0A
OVERLOAD = (255, 55, 95)     # #FF375F
BRAND    = (10, 132, 255)    # #0A84FF
INDIGO   = (88, 86, 214)
BG       = (242, 242, 247)
CARD     = (255, 255, 255)
LABEL    = (0, 0, 0)
SECOND   = (99, 99, 102)
TERT     = (142, 142, 147)
SEP      = (60, 60, 67, 36)

W, H = 393, 852
SCALE = 2
CW, CH = W * SCALE, H * SCALE

CJK = "C:/Windows/Fonts/msyh.ttc"
CJK_B = "C:/Windows/Fonts/msyhbd.ttc"

def font(size, bold=False):
    px = max(1, int(size))
    try:
        return ImageFont.truetype(CJK_B if bold else CJK, px)
    except OSError:
        return ImageFont.load_default()

EMOJI = None
try:
    EMOJI = ImageFont.truetype("C:/Windows/Fonts/seguiemj.ttf", 40)
except OSError:
    EMOJI = None

def new_screen():
    img = Image.new("RGB", (CW, CH), BG)
    return img, ImageDraw.Draw(img, "RGBA")

def rrect(d, box, r, fill=None, outline=None, width=1):
    d.rounded_rectangle(box, radius=r, fill=fill, outline=outline, width=width)

def text(d, xy, s, size, fill=LABEL, bold=False, anchor="la", align="left"):
    f = font(size, bold)
    if "\n" in s:
        d.multiline_text(xy, s, font=f, fill=fill, anchor=anchor, align=align, spacing=int(size*0.35))
    else:
        d.text(xy, s, font=f, fill=fill, anchor=anchor)

def tw(s, size, bold=False):
    return font(size, bold).getbbox(s)[2]

def emoji(d, xy, ch, size, anchor="la"):
    """Draw a single emoji glyph from Segoe UI Emoji."""
    if EMOJI:
        f = ImageFont.truetype("C:/Windows/Fonts/seguiemj.ttf", int(size))
        d.text(xy, ch, font=f, fill=LABEL, anchor=anchor, embedded_color=True)
    else:
        d.text(xy, ch, font=font(size), fill=LABEL, anchor=anchor)

def status_bar(d):
    # iOS: clock sits left of the Dynamic Island, indicators on the right
    text(d, (54*SCALE, 21*SCALE), "9:41", 15*SCALE, LABEL, True, anchor="lm")
    d.rounded_rectangle([CW//2-58*SCALE, 12*SCALE, CW//2+58*SCALE, 30*SCALE], radius=10*SCALE, fill=(24, 24, 26))
    d.rounded_rectangle([CW-56*SCALE, 15*SCALE, CW-32*SCALE, 28*SCALE], radius=4*SCALE, outline=(0, 0, 0, 90), width=SCALE)
    d.rounded_rectangle([CW-54*SCALE, 17*SCALE, CW-40*SCALE, 26*SCALE], radius=2*SCALE, fill=LABEL)
    d.rectangle([CW-30*SCALE, 18*SCALE, CW-27*SCALE, 25*SCALE], fill=(0, 0, 0, 90))
    for i in range(4):
        hgt = (3 + i*2) * SCALE
        x = CW - 72*SCALE + i*5*SCALE
        d.rectangle([x, 25*SCALE-hgt, x+3*SCALE, 25*SCALE], fill=LABEL)

def nav_bar(d, title):
    text(d, (CW//2, 62*SCALE), title, 17*SCALE, LABEL, True, anchor="mm")

def tab_bar(d, active):
    items = ["今日", "趋势", "手表", "我的"]
    top = CH - 82*SCALE
    d.rectangle([0, top, CW, CH], fill=(249, 249, 249, 235))
    d.line([(0, top), (CW, top)], fill=SEP, width=SCALE)
    for i, label in enumerate(items):
        x = CW * (2*i+1) // 8
        col = BRAND if i == active else TERT
        cy = top + 26*SCALE
        if i == 0:
            d.ellipse([x-11*SCALE, cy-11*SCALE, x+11*SCALE, cy+11*SCALE], outline=col, width=2*SCALE)
            for a in range(8):
                import math
                ang = a * math.pi / 4
                d.line([(x+6*SCALE*math.cos(ang), cy+6*SCALE*math.sin(ang)),
                        (x+11*SCALE*math.cos(ang), cy+11*SCALE*math.sin(ang))], fill=col, width=2*SCALE)
        elif i == 1:
            for k, hgt in enumerate((6, 10, 14)):
                bx = x - 8*SCALE + k*6*SCALE
                d.rectangle([bx, cy+8*SCALE-hgt*SCALE, bx+4*SCALE, cy+8*SCALE], fill=col)
        elif i == 2:
            d.rounded_rectangle([x-10*SCALE, cy-13*SCALE, x+10*SCALE, cy+13*SCALE], radius=9*SCALE, outline=col, width=2*SCALE)
            d.rounded_rectangle([x-5*SCALE, cy-7*SCALE, x+5*SCALE, cy+7*SCALE], radius=3*SCALE, outline=col, width=1*SCALE)
        else:
            d.ellipse([x-6*SCALE, cy-10*SCALE, x+6*SCALE, cy+2*SCALE], fill=col)
            d.ellipse([x-10*SCALE, cy, x+10*SCALE, cy+13*SCALE], fill=col)
        text(d, (x, top+50*SCALE), label, 10*SCALE, col, anchor="mm")

def score_ring(d, cx, cy, radius, score, color, sub):
    """radius in device px. Mirrors ScoreRing: 18pt line on a 128pt ring."""
    lw = 17*SCALE
    d.ellipse([cx-radius, cy-radius, cx+radius, cy+radius],
              outline=(color[0], color[1], color[2], 38), width=lw)
    d.arc([cx-radius, cy-radius, cx+radius, cy+radius], start=-90,
          end=-90 + 360*score/100.0, fill=color, width=lw)
    # anchor "ms" = middle-baseline, which keeps digits optically centred
    text(d, (cx, cy + 2*SCALE), str(score), 44, LABEL, True, anchor="ms")
    text(d, (cx, cy + 26*SCALE), sub, 16, SECOND, anchor="ms")

def card(d, box):
    rrect(d, box, 16*SCALE, fill=CARD)

def home_indicator(d):
    d.rounded_rectangle([CW//2-64*SCALE, CH-11*SCALE, CW//2+64*SCALE, CH-7*SCALE], radius=2*SCALE, fill=(0, 0, 0, 110))

def section_label(d, x, y, s):
    text(d, (x, y), s, 13*SCALE, SECOND, True)
    return y + 22*SCALE

# ---------------------------------------------------------------- Onboarding
def onboarding():
    img, d = new_screen()
    cx = CW // 2
    cy = 300*SCALE
    r = 62*SCALE
    d.ellipse([cx-r, cy-r, cx+r, cy+r], fill=BRAND)
    hr = 19*SCALE
    hy = cy - 8*SCALE
    d.ellipse([cx-2*hr, hy-hr, cx, hy+hr], fill=CARD)
    d.ellipse([cx, hy-hr, cx+2*hr, hy+hr], fill=CARD)
    d.polygon([(cx-2*hr+4*SCALE, hy+hr*0.5), (cx+2*hr-4*SCALE, hy+hr*0.5), (cx, hy+2.55*hr)], fill=CARD)

    text(d, (cx, 420*SCALE), "iWy", 36*SCALE, LABEL, True, anchor="mm")
    text(d, (cx, 470*SCALE), "看懂身体的压力与恢复，\n和过去的自己比。", 16*SCALE, SECOND, anchor="mm", align="center")

    for i in range(3):
        x = cx + (i-1)*18*SCALE
        fill = BRAND if i == 0 else (60, 60, 67, 60)
        d.ellipse([x-4*SCALE, 700*SCALE, x+4*SCALE, 708*SCALE], fill=fill)

    rrect(d, [24*SCALE, 728*SCALE, CW-24*SCALE, 778*SCALE], 14*SCALE, fill=BRAND)
    text(d, (cx, 753*SCALE), "继续", 17*SCALE, CARD, True, anchor="mm")
    home_indicator(d)
    img.save(f"{OUT}\\01-onboarding.png")

# ---------------------------------------------------------------- Today
def today():
    img, d = new_screen()
    status_bar(d)
    nav_bar(d, "今日")
    y = 86*SCALE

    # ---- recovery card (168)
    card(d, [16*SCALE, y, CW-16*SCALE, y+168*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "恢复分", 13*SCALE, SECOND, True)
    text(d, (CW-32*SCALE, y+14*SCALE), "基线 9/30 天", 11*SCALE, SECOND, anchor="ra")
    score_ring(d, 94*SCALE, y+96*SCALE, 48*SCALE, 76, RECOVERY, "恢复良好")

    rows = [("心率", "58 bpm", OVERLOAD), ("HRV", "112 ms", (255, 69, 58)), ("睡眠", "7.4 小时", INDIGO)]
    for i, (lab, val, col) in enumerate(rows):
        ry = y + 52*SCALE + i*30*SCALE
        d.ellipse([168*SCALE, ry+4*SCALE, 176*SCALE, ry+12*SCALE], fill=col)
        text(d, (184*SCALE, ry), lab, 12*SCALE, SECOND)
        text(d, (CW-32*SCALE, ry-1*SCALE), val, 13*SCALE, LABEL, True, anchor="ra")
    y += 168*SCALE + 12*SCALE

    # ---- stress card (118)
    card(d, [16*SCALE, y, CW-16*SCALE, y+118*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "当前压力", 13*SCALE, SECOND, True)
    d.ellipse([CW-76*SCALE, y+18*SCALE, CW-68*SCALE, y+26*SCALE], fill=RECOVERY)
    text(d, (CW-32*SCALE, y+14*SCALE), "平静", 15*SCALE, RECOVERY, True, anchor="ra")
    text(d, (32*SCALE, y+36*SCALE), "身体状态平稳，适合安排需要专注的事。", 11*SCALE, SECOND)
    for r_ in range(3):
        for c_ in range(7):
            lv = [[RECOVERY, BRAND, RECOVERY, RECOVERY, BRAND, None, CAUTION],
                  [BRAND, RECOVERY, RECOVERY, BRAND, RECOVERY, BRAND, None],
                  [RECOVERY, RECOVERY, BRAND, RECOVERY, RECOVERY, BRAND, RECOVERY]][r_][c_]
            x0 = 32*SCALE + c_*46*SCALE
            y0 = y + 60*SCALE + r_*21*SCALE
            col = (60, 60, 67, 38) if lv is None else (lv[0], lv[1], lv[2], 220)
            rrect(d, [x0, y0, x0+42*SCALE, y0+16*SCALE], 3*SCALE, fill=col)
    y += 118*SCALE + 12*SCALE

    # ---- habits
    y = section_label(d, 20*SCALE, y, "今日习惯")
    habits = [("💧", "喝水", 5, 8, 3, False), ("🧘", "呼吸", 2, 3, 12, False),
              ("☀️", "晒太阳", 1, 1, 5, True), ("😊", "心情", 1, 1, 21, True)]
    cw2 = (CW - 32*SCALE - 10*SCALE) // 2
    for i, (emo, label, cur, tgt, streak, done) in enumerate(habits):
        col = i % 2
        row = i // 2
        x0 = 16*SCALE + col*(cw2+10*SCALE)
        y0 = y + row*(104*SCALE+10*SCALE)
        card(d, [x0, y0, x0+cw2, y0+104*SCALE])
        emoji(d, (x0+16*SCALE, y0+12*SCALE), emo, 20*SCALE)
        if done:
            d.ellipse([x0+cw2-36*SCALE, y0+14*SCALE, x0+cw2-16*SCALE, y0+34*SCALE], fill=RECOVERY)
            d.line([(x0+cw2-31*SCALE, y0+24*SCALE), (x0+cw2-26*SCALE, y0+29*SCALE),
                    (x0+cw2-20*SCALE, y0+20*SCALE)], fill=CARD, width=2*SCALE)
        text(d, (x0+16*SCALE, y0+38*SCALE), label, 14*SCALE, LABEL, True)
        bx0, bx1 = x0+16*SCALE, x0+cw2-16*SCALE
        rrect(d, [bx0, y0+62*SCALE, bx1, y0+67*SCALE], 3*SCALE, fill=(60, 60, 67, 30))
        ratio = min(1.0, cur/tgt)
        fillc = RECOVERY if done else BRAND
        rrect(d, [bx0, y0+62*SCALE, bx0+(bx1-bx0)*ratio, y0+67*SCALE], 3*SCALE, fill=fillc)
        text(d, (bx0, y0+74*SCALE), f"{cur}/{tgt}", 12*SCALE, SECOND)
        if streak:
            text(d, (bx1, y0+74*SCALE), f"连续 {streak} 天", 11*SCALE, CAUTION, anchor="ra")
    y += 2*104*SCALE + 10*SCALE + 14*SCALE

    # ---- insight
    y = section_label(d, 20*SCALE, y, "洞察")
    card(d, [16*SCALE, y, CW-16*SCALE, y+64*SCALE])
    d.ellipse([28*SCALE, y+18*SCALE, 48*SCALE, y+38*SCALE], fill=(RECOVERY[0], RECOVERY[1], RECOVERY[2], 30))
    text(d, (38*SCALE, y+28*SCALE), "↑", 13*SCALE, RECOVERY, True, anchor="mm")
    text(d, (56*SCALE, y+12*SCALE), "HRV 比上周提升 12%", 13*SCALE, LABEL, True)
    text(d, (56*SCALE, y+34*SCALE), "本周均值高于上周，恢复能力在变好。", 10*SCALE, SECOND)

    tab_bar(d, 0)
    home_indicator(d)
    img.save(f"{OUT}\\02-today.png")

# ---------------------------------------------------------------- Trends
def trends():
    img, d = new_screen()
    status_bar(d)
    nav_bar(d, "趋势")
    y = 86*SCALE

    # ---- recovery bars 14d (160)
    card(d, [16*SCALE, y, CW-16*SCALE, y+160*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "恢复分 · 14 天", 13*SCALE, LABEL, True)
    text(d, (CW-32*SCALE, y+14*SCALE), "最近 76 分", 12*SCALE, SECOND, anchor="ra")
    scores = [55, 48, 62, 70, 38, 44, 58, 66, 72, 61, 40, 52, 68, 76]
    n = len(scores)
    gap = 5*SCALE
    bw = (CW - 64*SCALE - (n-1)*gap) / n
    for i, s in enumerate(scores):
        col = RECOVERY if s >= 67 else (CAUTION if s >= 34 else OVERLOAD)
        h_ = max(6*SCALE, s/100.0*82*SCALE)
        x0 = 32*SCALE + i*(bw+gap)
        y0 = y + 126*SCALE - h_
        rrect(d, [x0, y0, x0+bw, y+126*SCALE], 2*SCALE, fill=(col[0], col[1], col[2], 225))
    text(d, (32*SCALE, y+134*SCALE), "12/20", 10*SCALE, SECOND)
    text(d, (CW-32*SCALE, y+134*SCALE), "今天", 10*SCALE, SECOND, anchor="ra")
    y += 160*SCALE + 12*SCALE

    # ---- HRV line (164)
    card(d, [16*SCALE, y, CW-16*SCALE, y+164*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "HRV（SDNN）· 14 天", 13*SCALE, LABEL, True)
    text(d, (CW-32*SCALE, y+14*SCALE), "最近 112 ms", 12*SCALE, SECOND, anchor="ra")
    vals = [88, 92, 85, 96, 90, 101, 95, 99, 108, 102, 96, 105, 109, 112]
    lo, hi = 92.0, 108.0
    vmin, vmax = 80.0, 116.0
    def vy(v):
        return (y+118*SCALE) - (v-vmin)/(vmax-vmin)*(80*SCALE)
    d.rectangle([32*SCALE, vy(hi), CW-32*SCALE, vy(lo)], fill=(BRAND[0], BRAND[1], BRAND[2], 24))
    pts = [(32*SCALE + i*(CW-64*SCALE)/(len(vals)-1), vy(v)) for i, v in enumerate(vals)]
    d.line(pts, fill=BRAND, width=2*SCALE, joint="curve")
    p = pts[-1]
    d.ellipse([p[0]-3*SCALE, p[1]-3*SCALE, p[0]+3*SCALE, p[1]+3*SCALE], fill=BRAND)
    text(d, (32*SCALE, y+130*SCALE), "个人基线带 92–108 ms（P25–P75）", 10*SCALE, SECOND)
    y += 164*SCALE + 12*SCALE

    # ---- resting HR (144)
    card(d, [16*SCALE, y, CW-16*SCALE, y+144*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "静息心率 · 14 天", 13*SCALE, LABEL, True)
    text(d, (CW-32*SCALE, y+14*SCALE), "最近 54 bpm", 12*SCALE, SECOND, anchor="ra")
    rvals = [58, 57, 59, 56, 58, 55, 57, 54, 56, 55, 53, 55, 54, 54]
    rlo, rhi = 53.0, 58.5
    vmin2, vmax2 = 50.0, 61.0
    def vy2(v):
        return (y+96*SCALE) - (v-vmin2)/(vmax2-vmin2)*(64*SCALE)
    d.rectangle([32*SCALE, vy2(rhi), CW-32*SCALE, vy2(rlo)], fill=(255, 55, 95, 22))
    pts2 = [(32*SCALE + i*(CW-64*SCALE)/(len(rvals)-1), vy2(v)) for i, v in enumerate(rvals)]
    d.line(pts2, fill=OVERLOAD, width=2*SCALE, joint="curve")
    text(d, (32*SCALE, y+110*SCALE), "个人基线带 53–59 bpm", 10*SCALE, SECOND)
    y += 144*SCALE + 12*SCALE

    # ---- stress heatmap (146)
    card(d, [16*SCALE, y, CW-16*SCALE, y+146*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "压力分布 · 今天 24 小时", 13*SCALE, LABEL, True)
    legend_order = [RECOVERY, BRAND, CAUTION, OVERLOAD]
    lx = CW - 32*SCALE
    for col_, lab in reversed(list(zip(legend_order, ["平静", "一般", "紧张", "过载"]))):
        w_ = 8*SCALE + 6*SCALE + tw(lab, 10)
        d.ellipse([lx-w_, y+36*SCALE, lx-w_+8*SCALE, y+44*SCALE], fill=col_)
        text(d, (lx-w_+12*SCALE, y+40*SCALE), lab, 10*SCALE, SECOND, anchor="lm")
        lx -= w_ + 12*SCALE
    cols, rows = 6, 4
    cw_ = 42*SCALE
    levels = [RECOVERY, BRAND, BRAND, RECOVERY, CAUTION, BRAND,
              RECOVERY, RECOVERY, BRAND, CAUTION, OVERLOAD, BRAND,
              RECOVERY, BRAND, RECOVERY, RECOVERY, BRAND, RECOVERY,
              RECOVERY, BRAND, RECOVERY, BRAND, RECOVERY, None]
    for idx, lv in enumerate(levels):
        r_ = idx // cols
        c_ = idx % cols
        x0 = 32*SCALE + c_*(cw_+5*SCALE)
        y0 = y + 56*SCALE + r_*21*SCALE
        col = (60, 60, 67, 38) if lv is None else (lv[0], lv[1], lv[2], 220)
        rrect(d, [x0, y0, x0+cw_, y0+16*SCALE], 3*SCALE, fill=col)

    tab_bar(d, 1)
    home_indicator(d)
    img.save(f"{OUT}\\03-trends.png")

# ---------------------------------------------------------------- Watch
def watch():
    img, d = new_screen()
    status_bar(d)
    nav_bar(d, "手表")
    y = 88*SCALE
    cx = CW//2

    # ---- status card (188)
    card(d, [16*SCALE, y, CW-16*SCALE, y+188*SCALE])
    d.rounded_rectangle([cx-27*SCALE, y+22*SCALE, cx+27*SCALE, y+82*SCALE], radius=17*SCALE, outline=BRAND, width=3*SCALE)
    d.rounded_rectangle([cx-16*SCALE, y+34*SCALE, cx+16*SCALE, y+70*SCALE], radius=7*SCALE, outline=(BRAND[0], BRAND[1], BRAND[2], 140), width=2*SCALE)
    d.rectangle([cx+28*SCALE, y+34*SCALE, cx+31*SCALE, y+46*SCALE], fill=BRAND)
    d.rectangle([cx+28*SCALE, y+56*SCALE, cx+31*SCALE, y+64*SCALE], fill=BRAND)
    text(d, (cx, y+104*SCALE), "已与 iPhone 配对同步", 16*SCALE, LABEL, True, anchor="mm")
    text(d, (cx, y+126*SCALE), "最近同步 5 分钟前", 12*SCALE, SECOND, anchor="mm")
    text(d, (cx, y+152*SCALE), "手表端可查看恢复分、当前压力，\n并一键快记喝水、呼吸、晒太阳和心情。",
         11*SCALE, SECOND, anchor="mm", align="center")
    y += 188*SCALE + 14*SCALE

    # ---- 4 quick stats (86)
    kinds = [("💧", "5/8", "喝水", False), ("🧘", "2/3", "呼吸", False),
             ("☀️", "1/1", "晒太阳", True), ("😊", "1/1", "心情", True)]
    cw4 = (CW - 32*SCALE - 3*10*SCALE) // 4
    for i, (emo, nums, label, done) in enumerate(kinds):
        x0 = 16*SCALE + i*(cw4+10*SCALE)
        card(d, [x0, y, x0+cw4, y+86*SCALE])
        emoji(d, (x0+cw4//2, y+20*SCALE), emo, 17*SCALE, anchor="mm")
        text(d, (x0+cw4//2, y+46*SCALE), nums, 13*SCALE, RECOVERY if done else LABEL, True, anchor="mm")
        text(d, (x0+cw4//2, y+66*SCALE), label, 10*SCALE, SECOND, anchor="mm")
    y += 86*SCALE + 14*SCALE

    # ---- recent logs (250)
    card(d, [16*SCALE, y, CW-16*SCALE, y+250*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "最近快记", 13*SCALE, LABEL, True)
    logs = [("💧", "喝水", "5 分钟前", "手表", 2),
            ("🧘", "呼吸", "1 小时前", "手表", 0),
            ("☀️", "晒太阳", "今早 9:12", "手机", 0),
            ("😊", "心情", "昨天 22:40", "手表", 0),
            ("💧", "喝水", "昨天 21:05", "手表", 1)]
    ly = y + 44*SCALE
    for emo, label, when, src, amt in logs:
        emoji(d, (32*SCALE, ly), emo, 15*SCALE)
        text(d, (60*SCALE, ly-2*SCALE), label, 13*SCALE, LABEL, True)
        text(d, (60*SCALE, ly+17*SCALE), when, 10*SCALE, SECOND)
        if amt > 1:
            text(d, (CW-96*SCALE, ly+2*SCALE), f"×{amt}", 12*SCALE, SECOND, anchor="ra")
        twid = tw(src, 9) + 16*SCALE
        rrect(d, [CW-32*SCALE-twid, ly, CW-32*SCALE, ly+20*SCALE], 10*SCALE, fill=(60, 60, 67, 28))
        text(d, (CW-32*SCALE-twid//2, ly+10*SCALE), src, 9*SCALE, SECOND, anchor="mm")
        ly += 40*SCALE

    tab_bar(d, 2)
    home_indicator(d)
    img.save(f"{OUT}\\04-watch.png")

# ---------------------------------------------------------------- Profile
def profile():
    img, d = new_screen()
    status_bar(d)
    nav_bar(d, "我的")
    y = 86*SCALE

    # ---- baseline (116)
    card(d, [16*SCALE, y, CW-16*SCALE, y+116*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "个人基线", 13*SCALE, LABEL, True)
    text(d, (CW-32*SCALE, y+14*SCALE), "出分中", 11*SCALE, RECOVERY, True, anchor="ra")
    rrect(d, [32*SCALE, y+40*SCALE, CW-32*SCALE, y+46*SCALE], 3*SCALE, fill=(60, 60, 67, 30))
    rrect(d, [32*SCALE, y+40*SCALE, 32*SCALE+(CW-64*SCALE)*0.30, y+46*SCALE], 3*SCALE, fill=BRAND)
    text(d, (32*SCALE, y+56*SCALE), "已积累 9 / 30 天", 11*SCALE, SECOND)
    text(d, (32*SCALE, y+80*SCALE), "HRV 正常带 92–108 ms · 静息心率 53–59 bpm", 10*SCALE, SECOND)
    y += 116*SCALE + 12*SCALE

    # ---- badges (146)
    card(d, [16*SCALE, y, CW-16*SCALE, y+146*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "成就徽章", 13*SCALE, LABEL, True)
    badges = ["初次发芽 · 3 天", "一周连击 · 7 天", "半月坚持 · 14 天", "满月战士 · 30 天"]
    bw_ = (CW - 64*SCALE - 10*SCALE) // 2
    for i, b in enumerate(badges):
        col = i % 2
        row = i // 2
        x0 = 32*SCALE + col*(bw_+10*SCALE)
        y0 = y + 38*SCALE + row*(36*SCALE+8*SCALE)
        rrect(d, [x0, y0, x0+bw_, y0+36*SCALE], 10*SCALE, fill=(52, 199, 89, 26))
        d.ellipse([x0+12*SCALE, y0+15*SCALE, x0+18*SCALE, y0+21*SCALE], fill=RECOVERY)
        text(d, (x0+26*SCALE, y0+18*SCALE), b, 10*SCALE, (30, 150, 70), True, anchor="lm")
    text(d, (32*SCALE, y+124*SCALE), "当前最高连击 21 天", 10*SCALE, SECOND)
    y += 146*SCALE + 12*SCALE

    # ---- data & permissions (128)
    card(d, [16*SCALE, y, CW-16*SCALE, y+128*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "数据与权限", 13*SCALE, LABEL, True)
    items = [("健康数据授权", "已授权", RECOVERY), ("打开系统设置", "", SECOND), ("立即刷新数据", "", BRAND)]
    iy = y + 38*SCALE
    for i, (lab, val, col) in enumerate(items):
        text(d, (32*SCALE, iy), lab, 13*SCALE, col if i == 0 else LABEL)
        if val:
            text(d, (CW-32*SCALE, iy), val, 11*SCALE, RECOVERY, True, anchor="ra")
        d.line([(32*SCALE, iy+24*SCALE), (CW-32*SCALE, iy+24*SCALE)], fill=SEP, width=SCALE)
        iy += 30*SCALE
    y += 128*SCALE + 12*SCALE

    # ---- subscription (104)
    card(d, [16*SCALE, y, CW-16*SCALE, y+104*SCALE])
    text(d, (32*SCALE, y+14*SCALE), "iWy Plus", 13*SCALE, LABEL, True)
    text(d, (32*SCALE, y+38*SCALE), "V1.0 全部功能免费。未来订阅将包含：\n长周期报告、更多自定义习惯、iCloud 同步。",
         10*SCALE, SECOND)
    text(d, (32*SCALE, y+78*SCALE), "当前版本：免费体验版", 10*SCALE, BRAND, True)
    y += 104*SCALE + 16*SCALE

    text(d, (CW//2, y+6*SCALE), "iWy 不上传任何健康数据，所有计算都在设备本地完成。", 9*SCALE, SECOND, anchor="mm")
    text(d, (CW//2, y+22*SCALE), "iWy v1.0 · 本地优先", 9*SCALE, TERT, anchor="mm")

    tab_bar(d, 3)
    home_indicator(d)
    img.save(f"{OUT}\\05-profile.png")

onboarding()
today()
trends()
watch()
profile()

pad = 36
sheet = Image.new("RGB", (pad*6 + CW*5, CH + pad*2), (22, 22, 26))
x = pad
for name in ("01-onboarding", "02-today", "03-trends", "04-watch", "05-profile"):
    with Image.open(f"{OUT}\\{name}.png") as scr:
        sheet.paste(scr.convert("RGB"), (x, pad))
    x += CW + pad
sheet.save(f"{OUT}\\00-all-screens.png")
print("saved:", sorted(os.listdir(OUT)))
