import cairocffi as cairo, math, sys
S = 1024
out = sys.argv[1]
surf = cairo.ImageSurface(cairo.FORMAT_RGB24, S, S)
c = cairo.Context(surf)
def hexc(h, a=1.0):
    h = h.lstrip('#'); return (int(h[0:2],16)/255, int(h[2:4],16)/255, int(h[4:6],16)/255, a)
# background diagonal gradient
g = cairo.LinearGradient(0, S, S, 0)
g.add_color_stop_rgba(0, *hexc('#04302A'))
g.add_color_stop_rgba(0.55, *hexc('#0A6E55'))
g.add_color_stop_rgba(1, *hexc('#14B489'))
c.set_source(g); c.paint()
# soft glow top-right
rg = cairo.RadialGradient(S*0.78, S*0.2, 0, S*0.78, S*0.2, S*0.6)
rg.add_color_stop_rgba(0, 1, 1, 1, 0.20)
rg.add_color_stop_rgba(1, 1, 1, 1, 0)
c.set_source(rg); c.paint()
cx, cy, r = S*0.5, S*0.5, S*0.285
# faint full track
c.set_line_width(S*0.085); c.set_line_cap(cairo.LINE_CAP_ROUND)
c.set_source_rgba(1,1,1,0.16)
c.arc(cx, cy, r, 0, 2*math.pi); c.stroke()
# main arc (gauge): start 130deg, sweep 280deg (cairo angles clockwise from +x)
start = math.radians(130); end = start + math.radians(281)
ag = cairo.LinearGradient(cx - r, cy + r, cx + r, cy - r)
ag.add_color_stop_rgba(0, *hexc('#7CF5CF'))
ag.add_color_stop_rgba(1, *hexc('#FFFFFF'))
c.set_source(ag)
c.arc(cx, cy, r, start, end); c.stroke()
# head dot at the arc end
hx, hy = cx + r*math.cos(end), cy + r*math.sin(end)
c.set_source_rgba(*hexc('#FFFFFF'))
c.arc(hx, hy, S*0.062, 0, 2*math.pi); c.fill()
c.set_source_rgba(*hexc('#0A6E55'))
c.arc(hx, hy, S*0.026, 0, 2*math.pi); c.fill()
# center dot with halo (the "eye" of the watcher)
halo = cairo.RadialGradient(cx, cy, 0, cx, cy, S*0.16)
halo.add_color_stop_rgba(0, *hexc('#7CF5CF', 0.55))
halo.add_color_stop_rgba(1, *hexc('#7CF5CF', 0))
c.set_source(halo); c.arc(cx, cy, S*0.16, 0, 2*math.pi); c.fill()
c.set_source_rgba(*hexc('#7CF5CF'))
c.arc(cx, cy, S*0.072, 0, 2*math.pi); c.fill()
c.set_source_rgba(1,1,1,1)
c.arc(cx - S*0.018, cy - S*0.018, S*0.022, 0, 2*math.pi); c.fill()
surf.write_to_png(out)
print("wrote", out)
