"""Report each HDMI lane's untimed crossing into its OSER10, in nextpnr.

nextpnr's Gowin timing model has no arcs for the serializers (TOOL-050), so
the paths from the TMDS encoders' output flip-flops into the OSER10s' D0-D9
are checked for neither setup nor hold.  In this image pix_clk runs on
general routing, not a global clock (ae350_clock_check.py), so it reaches
each OSER10's PCLK and each encoder flip-flop's CLK with different route
delays.  One seed of build/ae350/x2 (seed 8) showed a one-pixel fault in the
green lane only, at particular green values, on every load, and its
neighbours did not (TinyExult VIDEO-005).  This measures, per lane:

  launch   pix_clk's route delay to the CLK of each flip-flop driving a D pin
  data     the route delay from that flip-flop to the D pin
  capture  pix_clk's route delay to the OSER10's PCLK
  arrive   launch + data, the data's arrival less the flip-flop's own
           clock-to-out, which is the same cell everywhere

and prints, for each lane, the earliest and latest arrival against capture.
A lane whose latest arrival is far past capture has the least setup margin,
and one whose earliest arrival is close to or before capture the least hold
margin.  Run it as a post-route hook, or with --run on a routed design:

    nextpnr-himbaechel ... --post-route tools/hdmi_lane_delay.py
"""
import sys

LANE_NAMES = {0: "blue", 1: "green", 2: "red", 3: "clock"}


def ns(net, user):
    try:
        return ctx.getDelayNS(ctx.getNetinfoRouteDelay(net, user))
    except Exception:
        return None


def port_net(cell, port):
    try:
        p = cell.ports[port]
    except Exception:
        return None
    return p.net


def user_delay(net, cell, port):
    """Route delay of `net` to `cell`.`port`, or None."""
    if net is None:
        return None
    for u in net.users:
        if u.cell is not None and u.cell.name == cell.name and u.port == port:
            return ns(net, u)
    return None


def lane_of(name):
    # hdmi.lane[2].ser10, as dvi_tx's generate names it
    i = name.find("lane[")
    if i < 0:
        return None
    try:
        return int(name[i + 5:name.index("]", i)])
    except ValueError:
        return None


rows = []
for cell_kv in ctx.cells:
    cell = cell_kv.second
    if cell.type != "OSER10":
        continue
    lane = lane_of(cell.name)
    pclk_net = port_net(cell, "PCLK")
    capture = user_delay(pclk_net, cell, "PCLK")
    fclk = user_delay(port_net(cell, "FCLK"), cell, "FCLK")
    arrivals = []
    for k in range(10):
        dnet = port_net(cell, "D%d" % k)
        if dnet is None or dnet.driver is None or dnet.driver.cell is None:
            continue
        drv = dnet.driver.cell
        data = user_delay(dnet, cell, "D%d" % k)
        launch = user_delay(port_net(drv, "CLK"), drv, "CLK")
        if data is None:
            continue
        arrivals.append((k, (launch or 0.0) + data, launch, data, drv.name))
    rows.append((lane, cell.name, capture, fclk, arrivals))

for lane, name, capture, fclk, arrivals in sorted(rows, key=lambda r: (r[0] is None, r[0])):
    label = LANE_NAMES.get(lane, "?")
    if not arrivals:
        print("HDMI %-5s %s: no driven data pins (constant)" % (label, name))
        continue
    early = min(arrivals, key=lambda a: a[1])
    late = max(arrivals, key=lambda a: a[1])
    print("HDMI %-5s capture %s fclk %s  arrive early %.3f (D%d) late %.3f (D%d)  "
          "late-capture %+.3f early-capture %+.3f ns"
          % (label, "%.3f" % capture if capture is not None else "?",
             "%.3f" % fclk if fclk is not None else "?",
             early[1], early[0], late[1], late[0],
             late[1] - (capture or 0.0), early[1] - (capture or 0.0)))
    for k, arr, launch, data, drv in sorted(arrivals):
        print("    D%d arrive %.3f = launch %s + data %.3f  from %s"
              % (k, arr, "%.3f" % launch if launch is not None else "?", data, drv))
sys.stdout.flush()
