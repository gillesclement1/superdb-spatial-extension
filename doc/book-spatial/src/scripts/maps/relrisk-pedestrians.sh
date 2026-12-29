#!/bin/sh
# usage: sh relrisk-pedestrians.sh DATA OUTPUT.svg
# The map of spatial.relrisk: where the collisions that hurt a pedestrian are more frequent than the other collisions,
# Montréal, 2012-2021, at the centres of hexagons of 1 km².
#   DATA  the repository's data/ (collisions/montreal-hex.jsonl, montreal/land.jsonl, montreal/admin.jsonl)
# The data hold counts per hexagon of 0.25 km² only: ped (collisions with a pedestrian victim) and other.  The
# points are a reproducible sample at the centres of these hexagons, one pedestrian collision in 9 and one other
# collision in 180 (systematic, with an offset per hexagon: floor((n + offset) / k) points), which keeps the pairs
# under the limit of spatial.relrisk; rr_norm, the ratio of the two densities each of mass 1, does not depend on the
# sampling rates.  The targets are the hexagons of 1 km² whose centre is on land; sigma 1.2 km.  The summary goes
# to stderr.
set -eu
[ $# -eq 2 ] || { echo "usage: relrisk-pedestrians.sh DATA OUTPUT.svg" >&2; exit 2; }
. "$(dirname "$0")/map-lib.sh"
geo_work
geo_libs geo-relrisk geo-hex geo-scan st-extra
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. the targets: the hexagons of 1 km² on land
map_cells "$D/montreal/land.jsonl" 1.0 "$T/cells.bsup"
# 2. the sample of points, and the targets
run -o "$T/in.bsup" -c "
  fork
    ( from '$D/collisions/montreal-hex.jsonl'
      | fork ( values {c, r, case:true, m:(ped + (c * 31 + r * 17 + 1000000) % 9) / 9} )
             ( values {c, r, case:false, m:(other + (c * 31 + r * 17 + 1000000) % 180) / 180} )
      | where m > 0 | unnest i:=spatial._st_range(m) with c, r, case
      | values {pid:f'{c}_{r}_{case}_{i}', lon:spatial.hex_center(c, r, 0.25)[0], lat:spatial.hex_center(c, r, 0.25)[1], case} )
    ( from '$T/cells.bsup' | values {cid:f'{c}_{r}', lon:spatial.hex_center(c, r, 1.0)[0], lat:spatial.hex_center(c, r, 1.0)[1]} )"
run -s -c "aggregate points:=count() filter (has(this, 'pid')), targets:=count() filter (has(this, 'cid'))" "$T/in.bsup" >&2
# 3. the relative risk at the targets; a target with fewer than 20 pedestrian collisions within 1.5 km (all of
# them, not the sample) is left out: its estimate comes from the tails of distant kernels
run -o "$T/sup.bsup" -c "from '$T/cells.bsup' | values {cid:f'{c}_{r}', xy:spatial.transform(spatial.point(spatial.hex_center(c, r, 1.0)[0], spatial.hex_center(c, r, 1.0)[1]), 4326, 32198).coordinates}
  | join (from '$D/collisions/montreal-hex.jsonl'
          | values {ped, xy:spatial.transform(spatial.point(spatial.hex_center(c, r, 0.25)[0], spatial.hex_center(c, r, 0.25)[1]), 4326, 32198).coordinates}) as {t, h}
      on true
  | where (t.xy[0] - h.xy[0]) * (t.xy[0] - h.xy[0]) + (t.xy[1] - h.xy[1]) * (t.xy[1] - h.xy[1]) <= 1500.0 * 1500.0
  | aggregate ped:=sum(h.ped) by cid:=t.cid"
run -o "$T/rr0.bsup" -c "spatial.relrisk 32198, 1200.0 | where has(this, 'cid') and not is_error(rr_norm) | values {cid, rr_norm}" "$T/in.bsup"
run -o "$T/rr.bsup" -c "from '$T/rr0.bsup' | join (from '$T/sup.bsup') as {g, s} on g.cid == s.cid
  | values {cid:g.cid, rr:g.rr_norm, ped:s.ped,
            k:s.ped < 20 ? 5 : g.rr_norm < 0.5 ? 0 : g.rr_norm < 0.8 ? 1 : g.rr_norm < 1.25 ? 2 : 3}"
run -s -c "aggregate targets:=count(), rr_min:=min(rr), rr_max:=max(rr), k0:=count() filter (k == 0), k1:=count() filter (k == 1),
                     k2:=count() filter (k == 2), k3:=count() filter (k == 3), few:=count() filter (k == 5)" "$T/rr.bsup" >&2
# 4. the map (land and limits are already in Québec Lambert)
run -f line -o "$OUT" -c "
  const COL = ['#2166ac', '#92c5de', '#d9d9d9', '#e8825f']
  const LAB = ['under 0.5', '0.5–0.8', '0.8–1.25', '1.25 or more']
  fn frame(): ( cs_frame_e({xmin:-430500.0, ymin:170500.0, xmax:-385500.0, ymax:205000.0}, 728.0, 16.0, 58.0) )
  fn lam(g): ( spatial.assvg_opts(g, 1, 0) )
  fork
    ( from '$D/montreal/land.jsonl' | aggregate d:=collect(lam(geometry))
      | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$T/rr.bsup' | where k < 5 | values {k, cr:split(cid, '_')}
      | values {k, d:cs_d(spatial.hex_polygon(cr[0]::int64, cr[1]::int64, 1.0))}
      | aggregate d:=collect(d) by k
      | values {o:2 + k, s:cs_path('cell', COL[k], join(d, ' '))} )
    ( from '$D/montreal/admin.jsonl' | aggregate d:=collect(lam(geometry))
      | values {o:8, s:concat(cs_path('lim', '', join(d, ' ')), cs_close(frame()),
                              cs_scale(frame(), 30.0, frame().top + frame().h - 14.0, 5000.0, '5 km'))} )
    ( from '$T/rr.bsup' | aggregate n:=count() filter (k < 5), few:=count() filter (k == 5)
      | values {o:9, s:concat(
          cs_text(16.0, frame().top + frame().h + 24.0, '', 'Relative risk:'),
          join([unnest [0, 1, 2, 3] | values cs_key(110.0 + 100.0 * this, frame().top + frame().h + 24.0, '', COL[this], LAB[this])], ''),
          cs_text(16.0, frame().top + frame().h + 46.0, '',
            f'{n} hexagons of 1 km² ({few} left blank: fewer than 20 pedestrian collisions within 1.5 km); Gaussian kernel of 1.2 km.'),
          cs_foot(16.0, frame().top + frame().h + 68.0, [
            'Contains data from Ville de Montréal, \"Collisions routières\" (2012–2021), Données ouvertes de la Ville de Montréal, CC BY 4.0.',
            'Aggregated to hexagons by the authors. Not endorsed by the Ville de Montréal. Limits: Ville de Montréal, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 98.0)::int64,
              'Collisions that hurt a pedestrian, relative to all collisions, Montréal',
              'Kernel relative risk (spatial.relrisk), 2012–2021, at the centres of hexagons of 1 km²',
              '.cell{stroke:#ffffff;stroke-width:.4;vector-effect:non-scaling-stroke}',
              '.cell{stroke:#191919}'),
      cs_open(frame(), 'mr'), join([unnest s | sort o | values s], ''))"
