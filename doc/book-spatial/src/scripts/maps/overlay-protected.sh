#!/bin/sh
# usage: sh overlay-protected.sh DATA OUTPUT.svg
# The map of geo_overlay: the protected areas of Estrie cut by its municipalities, and the share of each
# municipality that is protected.
#   DATA  the repository's data/ (aires-protegees/estrie.jsonl, sda/estrie.jsonl, grhq/estrie-water.jsonl)
# Three overlays (scripts/geo-overlay.sh):
#   union          of the protected areas, which overlap (a park can also be a wildlife habitat): U
#   intersection   municipalities × U: the protected part of each municipality, counted once
#   intersection   protected areas × municipalities: the pieces drawn, coloured by the designation of their area
# The summary goes to stderr: the protected area of the region, and the five municipalities with the largest share.
set -eu
[ $# -eq 2 ] || { echo "usage: overlay-protected.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra
I="$I -I $H/card.spq"
# a driver of scripts/, with the same binary and library
overlay() { SUPER="$S" GEO_LIB="$P" sh "$H/../geo-overlay.sh" "$@" 2> /dev/null; }
D=$1 OUT=$2

run -o "$T/ap.bsup" -c "values {fid, geometry}" "$D/aires-protegees/estrie.jsonl"
run -o "$T/mun.bsup" -c "values {fid, geometry}" "$D/sda/estrie.jsonl"
overlay union "$T/ap.bsup" - "$T/u.bsup"
run -o "$T/u1.bsup" -c "values {fid:1, geometry}" "$T/u.bsup"
overlay intersection "$T/mun.bsup" "$T/u1.bsup" "$T/mu.bsup"
overlay intersection "$T/ap.bsup" "$T/mun.bsup" "$T/pieces.bsup"

# the share of each municipality: its protected area over its area
run -o "$T/share.bsup" -c "
  from '$T/mu.bsup' | values {...this, side:'p'}
  | join (from '$D/sda/estrie.jsonl') as {p, m} on p.a == m.fid
  | values {fid:m.fid, name:m.name, km2:spatial.area(p.geometry) / 1e6, total:spatial.area(m.geometry) / 1e6,
            c:spatial.centroid(p.geometry).coordinates}
  | values {...this, share:km2 / total}"
run -s -c "aggregate km2:=sum(km2) | values {protected_km2:round(km2)}" "$T/share.bsup" >&2
run -s -c "sort -r share | head 5 | values {name, km2:round(km2 * 10.0) / 10.0, share:round(share * 1000.0) / 10.0}" "$T/share.bsup" >&2

# the map
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-73.10, 45.00, -70.45, 45.96], 728.0, 16.0, 58.0) )
  fn cat(g): ( g == 'Parc national du Québec' ? 2
               : g == 'Réserve naturelle reconnue' or g == 'Milieu naturel de conservation volontaire' ? 1 : 0 )
  const COL = ['cat0', 'cat1', 'cat2']
  fork
    ( from '$D/sda/estrie.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:1, s:cs_path('land', '', join(d, ' '))} )
    ( from '$D/grhq/estrie-water.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:2, s:cs_path('lake', '', join(d, ' '))} )
    ( from '$T/pieces.bsup' | values {...this, side:'p'}
      | join (from '$D/aires-protegees/estrie.jsonl') as {p, a} on p.a == a.fid
      | values {k:cat(a.group), d:cs_d(p.geometry)}
      | aggregate d:=collect(d) by k
      | values {o:3 + k, s:cs_path(COL[k], '', join(d, ' '))} )
    ( from '$D/sda/estrie.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:6, s:cs_path('lim', '', join(d, ' '))} )
    ( from '$T/share.bsup' | sort -r share | head 3
      | values {p:cs_px(frame(), c[0], c[1]), name, share}
      | aggregate t:=collect(concat(cs_dot('mark', p, 2.5),
                                    cs_text(p[0] + 5.0, p[1] - 4.0, 'lab halo', f'{name} {round(share * 100.0)}%')))
      | values {o:7, s:concat(cs_close(frame()), join(t, ''))} )
    ( from '$T/share.bsup' | aggregate km2:=sum(km2) | values {...this, side:'p'}
      | join (from '$D/sda/estrie.jsonl' | aggregate total:=sum(spatial.area(geometry)) / 1e6 | values {total, side:'p'}) as {p, r}
          on p.side == r.side
      | values {km2:p.km2, total:r.total}
      | values {o:9, s:concat(
          cs_key(16.0, frame().top + frame().h + 24.0, 'cat2', '', 'National park'),
          cs_key(136.0, frame().top + frame().h + 24.0, 'cat1', '', 'Private-land conservation'),
          cs_key(326.0, frame().top + frame().h + 24.0, 'cat0', '', 'Other designations'),
          cs_scale(frame(), 600.0, frame().top + frame().h + 24.0, 20000.0, '20 km'),
          cs_text(16.0, frame().top + frame().h + 46.0, '',
                  f'Protected: {round(km2)} km² of {round(total)} km² ({round(km2 / total * 1000.0) / 10.0} %), overlaps counted once. Labels: the three largest shares.'),
          cs_foot(16.0, frame().top + frame().h + 68.0, [
            'Protected areas: Registre des aires protégées et des AMCE au Québec, MELCCFP (Government of Québec), via Données Québec, CC BY 4.0.',
            'Accessed 2026-12-25. Modified: geometry and designation only.',
            'Boundaries: SDA, MRNF; hydrography: GRHQ, MRNF (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 112.0)::int64,
              'Protected areas by municipality, Estrie',
              'The protected areas cut by the municipal limits (geo_overlay intersection), and the share of each municipality',
              '.water{fill:#e6e6e1}.lake{fill:#dce8f2}.cat0{fill:#257de0}.cat1{fill:#f47230}.cat2{fill:#00b894}.mark{fill:#191919}',
              '.water{fill:#202020}.lake{fill:#1f3140}.cat0{fill:#338ced}.cat1{fill:#e76624}.cat2{fill:#00a888}.mark{fill:#efefef}'),
      cs_open(frame(), 'm2'), join([unnest s | sort o | values s], ''))"
