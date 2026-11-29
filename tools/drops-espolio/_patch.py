import io
p = 'concept-card.py'
s = io.open(p, encoding='utf-8').read()

def rep(a, b):
    global s
    assert a in s, a[:60]
    s = s.replace(a, b)

rep("PADX = 26                  # folga para a moldura nao ser cortada",
    "PADX = 26                  # folga para a moldura nao ser cortada\nPADY = 22")

rep('card = Image.new("RGBA", (sc(W + PADX * 2), sc(H)), (0, 0, 0, 0))',
    'card = Image.new("RGBA", (sc(W + PADX * 2), sc(H + PADY * 2)), (0, 0, 0, 0))')

rep("    # vinculo\n    text(inner, PX0 + 18, 650,",
    "    # vinculo\n    rule(inner, PX0 + 18, PX1 - 18, 641, 34)\n    text(inner, PX0 + 18, 650,")

rep("    put(card, inner, PADX, 0)\n\n    # ---------------- moldura gotica",
    """    put(card, inner, PADX, PADY)

    # nevoa fria dentro do arco (aparece pelo vao da coroa)
    mist = Image.new("RGBA", card.size, (0, 0, 0, 0))
    dm = ImageDraw.Draw(mist)
    dm.ellipse([sc(PADX + 90), sc(PADY + 30), sc(PADX + 450), sc(PADY + 220)],
               fill=(70, 150, 190, 34))
    dm.ellipse([sc(PADX + 170), sc(PADY + 40), sc(PADX + 370), sc(PADY + 190)],
               fill=(120, 90, 190, 26))
    mist = mist.filter(ImageFilter.GaussianBlur(sc(34)))
    card.alpha_composite(mist)

    # ---------------- moldura gotica""")

rep("    put(card, body, PADX, 180)\n    put(card, crown, PADX, 0)",
    "    put(card, body, PADX, PADY + 180)\n    put(card, crown, PADX, PADY)")

rep("crown = boost(crown.resize((sc(W), int(sc(W) * crown.height / crown.width)), Image.LANCZOS))",
    "crown = boost(crown.resize((sc(W), int(sc(W) * crown.height / crown.width)), Image.LANCZOS),\n              b=1.34, c=1.10, col=1.16)")

rep("body = boost(body.resize((sc(W), sc(900)), Image.LANCZOS))",
    "body = boost(body.resize((sc(W), sc(900)), Image.LANCZOS), b=1.14, c=1.05, col=1.06)")

rep("    bw, bh = CW + padx * 2, H + pady * 2",
    "    CH = H + PADY * 2\n    bw, bh = CW + padx * 2, CH + pady * 2")

rep('sh = Image.new("RGBA", (sc(CW) + sc(70), sc(H) + sc(70)), (0, 0, 0, 0))',
    'sh = Image.new("RGBA", (sc(CW) + sc(70), sc(CH) + sc(70)), (0, 0, 0, 0))')

rep("ImageDraw.Draw(sh).rounded_rectangle([sc(35), sc(35), sc(CW + 35), sc(H + 35)],",
    "ImageDraw.Draw(sh).rounded_rectangle([sc(35), sc(35), sc(CW + 35), sc(CH + 35)],")

rep("cy = pady + (y0 + y1) / 2", "cy = pady + PADY + (y0 + y1) / 2")
rep("text(bg, padx + CW / 2, pady + H + 32,", "text(bg, padx + CW / 2, pady + CH + 30,")

io.open(p, 'w', encoding='utf-8').write(s)
print('patched')
