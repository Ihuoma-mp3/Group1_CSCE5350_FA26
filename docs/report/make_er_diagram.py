"""Draws the final ER diagram (crow's-foot notation) as a vector PDF + PNG.
Usage: python3 make_er_diagram.py          -> er_diagram.pdf, er_diagram.png
The attribute lists mirror sql/01_schema.sql."""
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, Circle, Rectangle

W, H = 7.2, 4.35
fig, ax = plt.subplots(figsize=(W, H))
ax.set_xlim(0, W); ax.set_ylim(0, H); ax.set_aspect("equal"); ax.axis("off")

INK = "#222222"
HDR_H, ROW_H, PAD = 0.20, 0.135, 0.05
FS_HDR, FS_ATTR, FS_LBL = 7.2, 6.0, 6.0

ENTITIES = {  # name: (centre x, top y, width, header colour, attributes)
    "TECHNICIANS":    (0.55, None, 1.10, "#f3d1e8", [("PK", "technician_id"), ("", "full_name"), ("", "email"), ("", "specialty"), ("", "is_active")]),
    "ASSIGNMENTS":    (2.43, None, 1.20, "#cfeacb", [("PK", "assignment_id"), ("FK", "ticket_id"), ("FK", "technician_id"), ("", "assigned_at"), ("", "unassigned_at")]),
    "TICKETS":        (4.56, None, 1.60, "#cfe0f7", [("PK", "ticket_id"), ("FK", "user_id"), ("FK", "asset_id"), ("", "title"), ("", "description"), ("", "priority"), ("", "status"), ("", "created_at"), ("", "closed_at")]),
    "USERS":          (6.64, None, 1.10, "#f3d1e8", [("PK", "user_id"), ("", "full_name"), ("", "email"), ("", "user_type"), ("", "department")]),
    "STATUS_HISTORY": (3.95, None, 1.30, "#fdeeb8", [("PK", "history_id"), ("FK", "ticket_id"), ("", "old_status"), ("", "new_status"), ("", "changed_at")]),
    "ASSETS":         (5.25, None, 1.10, "#dccbf0", [("PK", "asset_id"), ("", "asset_tag"), ("", "asset_type"), ("", "description")]),
    "RESOLUTIONS":    (4.56, None, 1.50, "#cfe0f7", [("PK", "resolution_id"), ("FK", "ticket_id (unique)"), ("", "resolution_summary"), ("", "resolved_at")]),
}

def height(n):
    return HDR_H + ROW_H * n + 0.06

YC = 2.10                         # y of the main row (centre of TICKETS)
box = {}                          # name -> (x0, y0, x1, y1)
def place(name, cy=None, top=None, bottom=None):
    cx, _, w, _, attrs = ENTITIES[name]
    h = height(len(attrs))
    if cy is not None: y1 = cy + h / 2
    elif top is not None: y1 = top
    else: y1 = bottom + h
    box[name] = (cx - w / 2, y1 - h, cx + w / 2, y1)

for n in ("TECHNICIANS", "ASSIGNMENTS", "TICKETS", "USERS"):
    place(n, cy=YC)
TICK_TOP, TICK_BOT = box["TICKETS"][3], box["TICKETS"][1]
place("STATUS_HISTORY", bottom=TICK_TOP + 0.58)
place("ASSETS", bottom=TICK_TOP + 0.58)
place("RESOLUTIONS", top=TICK_BOT - 0.50)

def draw_entity(name):
    cx, _, w, colour, attrs = ENTITIES[name]
    x0, y0, x1, y1 = box[name]
    ax.add_patch(FancyBboxPatch((x0, y0), x1 - x0, y1 - y0, boxstyle="round,pad=0,rounding_size=0.04",
                                fc="white", ec=INK, lw=0.9, zorder=3))
    ax.add_patch(FancyBboxPatch((x0, y1 - HDR_H), x1 - x0, HDR_H, boxstyle="round,pad=0,rounding_size=0.04",
                                fc=colour, ec=INK, lw=0.9, zorder=4))
    ax.text(cx, y1 - HDR_H / 2, name, ha="center", va="center", fontsize=FS_HDR, fontweight="bold", color=INK, zorder=5)
    for i, (tag, attr) in enumerate(attrs):
        y = y1 - HDR_H - 0.035 - ROW_H * (i + 0.5)
        if tag:
            ax.text(x0 + 0.05, y, tag, ha="left", va="center", fontsize=FS_ATTR - 0.6, fontweight="bold", color="#555555", zorder=5)
        weight = "bold" if tag == "PK" else "normal"
        style = "italic" if tag == "FK" else "normal"
        ax.text(x0 + 0.27, y, attr, ha="left", va="center", fontsize=FS_ATTR, fontweight=weight, fontstyle=style, color=INK, zorder=5)

# ---- crow's-foot end symbols -------------------------------------------
def end_symbol(px, py, dx, dy, kind):
    """(px,py) = point on the entity edge; (dx,dy) = unit vector pointing away from the entity."""
    nx, ny = -dy, dx                      # perpendicular
    def P(a, b=0.0): return (px + dx * a + nx * b, py + dy * a + ny * b)
    def tick(a, half=0.055):
        (x0, y0), (x1, y1) = P(a, -half), P(a, half)
        ax.plot([x0, x1], [y0, y1], color=INK, lw=0.9, zorder=6, solid_capstyle="butt")
    def fork(length=0.13, spread=0.065):
        apex = P(length)
        for b in (-spread, 0.0, spread):
            e = P(0.0, b)
            ax.plot([apex[0], e[0]], [apex[1], e[1]], color=INK, lw=0.9, zorder=6)
    def circle(a, r=0.038):
        cx, cy = P(a)
        ax.add_patch(Circle((cx, cy), r, fc="white", ec=INK, lw=0.9, zorder=7))
    if kind == "one":            # exactly one:  ||
        tick(0.09); tick(0.15)
    elif kind == "zero_one":     # zero or one:  o|
        tick(0.09); circle(0.19)
    elif kind == "zero_many":    # zero or many: o<
        fork(); circle(0.19)

def connect(path, label, a_end, b_end, label_at=None, label_off=(0, 0.13), rot=0, ha="center"):
    xs, ys = zip(*path)
    ax.plot(xs, ys, color=INK, lw=0.9, zorder=2)
    (x0, y0), (x1, y1) = path[0], path[1]
    d0 = ((x1 - x0), (y1 - y0)); L0 = (d0[0] ** 2 + d0[1] ** 2) ** 0.5
    end_symbol(x0, y0, d0[0] / L0, d0[1] / L0, a_end)
    (x0, y0), (x1, y1) = path[-1], path[-2]
    d1 = ((x1 - x0), (y1 - y0)); L1 = (d1[0] ** 2 + d1[1] ** 2) ** 0.5
    end_symbol(x0, y0, d1[0] / L1, d1[1] / L1, b_end)
    lx, ly = label_at
    ax.text(lx + label_off[0], ly + label_off[1], label, ha=ha, va="center", fontsize=FS_LBL,
            fontstyle="italic", color=INK, rotation=rot, zorder=8)

# ---- relationships ------------------------------------------------------
Tb, Ab, Ub, Hb, Sb, Rb, Xb = (box[n] for n in ("TECHNICIANS", "ASSIGNMENTS", "TICKETS", "USERS", "STATUS_HISTORY", "ASSETS", "RESOLUTIONS"))
# NOTE variable names: Tb=TECHNICIANS, Ab=ASSIGNMENTS, Ub=TICKETS, Hb=USERS, Sb=STATUS_HISTORY, Rb=ASSETS, Xb=RESOLUTIONS
connect([(Tb[2], YC), (Ab[0], YC)], "assigned to", "one", "zero_many", label_at=((Tb[2] + Ab[0]) / 2, YC))
connect([(Ub[0], YC), (Ab[2], YC)], "has", "one", "zero_many", label_at=((Ub[0] + Ab[2]) / 2, YC))
connect([(Hb[0], YC), (Ub[2], YC)], "submits", "one", "zero_many", label_at=((Hb[0] + Ub[2]) / 2, YC))
sh_x = ENTITIES["STATUS_HISTORY"][0]; as_x = ENTITIES["ASSETS"][0]; rs_x = ENTITIES["RESOLUTIONS"][0]
connect([(sh_x, Ub[3]), (sh_x, Sb[1])], "records", "one", "zero_many", label_at=(sh_x, (Ub[3] + Sb[1]) / 2), label_off=(0.08, 0.0), ha="left")
connect([(as_x, Ub[3]), (as_x, Rb[1])], "references", "zero_many", "zero_one", label_at=(as_x, (Ub[3] + Rb[1]) / 2), label_off=(0.08, 0.0), ha="left")
connect([(rs_x, Ub[1]), (rs_x, Xb[3])], "has resolution", "one", "zero_one", label_at=(rs_x, (Ub[1] + Xb[3]) / 2), label_off=(0.08, 0.0), ha="left")

for n in ENTITIES:
    draw_entity(n)

# ---- legend --------------------------------------------------------------
lx, ly = 0.05, 0.12
ax.text(lx, ly + 0.45, "Legend", fontsize=6.4, fontweight="bold", color=INK, ha="left", va="center")
ax.text(lx, ly + 0.30, "PK  primary key (bold)     FK  foreign key (italic)", fontsize=5.8, color=INK, ha="left", va="center")
ax.text(lx, ly + 0.16, "||  exactly one      o|  zero or one      o<  zero or many", fontsize=5.8, color=INK, ha="left", va="center")
ax.text(lx, ly + 0.02, "Each mark counts rows at its end for one row at the other.", fontsize=5.8, color=INK, ha="left", va="center")
ax.text(lx, ly + 0.91, "Workflow rules", fontsize=6.4, fontweight="bold", color=INK, ha="left", va="center")
ax.text(lx, ly + 0.76, "At most one assignment per ticket has no end time.", fontsize=5.8, color=INK, ha="left", va="center")
ax.text(lx, ly + 0.62, "Closing requires a recorded resolution.", fontsize=5.8, color=INK, ha="left", va="center")

fig.savefig("er_diagram.pdf", bbox_inches="tight", pad_inches=0.02)
fig.savefig("er_diagram.png", dpi=220, bbox_inches="tight", pad_inches=0.02)
print("boxes:", {k: tuple(round(v, 2) for v in b) for k, b in box.items()})
