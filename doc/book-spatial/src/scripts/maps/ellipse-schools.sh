#!/bin/sh
# usage: sh ellipse-schools.sh DATA OUTPUT.svg
# The map of spatial.mean_center and spatial.std_ellipse: the public French-language schools of the Capitale-Nationale
# (preschool, elementary and secondary), the mean centre and the standard deviational ellipse of those of each of
# its five centres de services scolaires.
#   DATA  the repository's data/ (meq/capitale-nationale.jsonl, meq/css-capitale-nationale.jsonl)
# A school belongs to the centre whose territory contains it (spatial.contains); the centres and ellipses are computed in
# Québec Lambert (EPSG:32198), each school with weight 1.  The summary goes to stderr: n, the centre and the axes of
# each ellipse.
set -eu
[ $# -eq 2 ] || { echo "usage: ellipse-schools.sh DATA OUTPUT.svg" >&2; exit 2; }
GEO_LIB=${GEO_LIB:-$(cd "$(dirname "$0")/../../lib" && pwd)}
. "$(dirname "$0")/../geo-lib.sh"
geo_work
geo_libs st-extra geo-points
I="$I -I $H/card.spq"
D=$1 OUT=$2

# 1. each school with its centre de services, then the centre and the ellipse of each
run -o "$T/schools.bsup" -c "
  from '$D/meq/capitale-nationale.jsonl' | values {...this, side:'s'}
  | join (from '$D/meq/css-capitale-nationale.jsonl') as {s, c} on true
  | where spatial.contains(c.geometry, spatial.point(s.lon, s.lat))
  | values {css:c.code, lon:s.lon, lat:s.lat, secondary:grep('Secondaire', s.level)}"
run -o "$T/ellipses.bsup" -c "values {g:css, lon, lat, w:1.0} | spatial.std_ellipse 32198" "$T/schools.bsup"
run -s -c "values {css:g, n, lon:round(lon * 1000) / 1000, lat:round(lat * 1000) / 1000, sx_km:round(sigma_x / 100) / 10,
                   sy_km:round(sigma_y / 100) / 10, theta:round(theta)} | sort css" "$T/ellipses.bsup" >&2

# 2. the map: the territories tinted, the schools, the ellipses and their centres
run -f line -o "$OUT" -c "
  fn frame(): ( cs_frame([-72.45, 46.52, -69.8, 47.98], 728.0, 16.0, 58.0) )
  const IBOX = [-71.56, 46.7, -71.04, 46.99]
  fn inset(): ( cs_frame(IBOX, 330.0, 28.0, 70.0) )
  const CODES = ['731000', '732000', '733000', '734000', '735000']
  const KX = [16.0, 150.0, 284.0, 418.0, 594.0]
  fn k(code): ( [unnest [{a:CODES, c:code}] | unnest i:=spatial._st_range(len(a)) with a, c | where a[i] == c | values i][0] )
  fn short(n): ( replace(replace(replace(replace(n, 'CSS de la ', ''), 'CSS des ', ''), 'CSS de ', ''), 'CSS ', '') )
  fork
    ( from '$D/meq/css-capitale-nationale.jsonl' | aggregate d:=collect(cs_path(f'land t{k(code)}', '', cs_d(geometry)))
      | values join(d, '') | aggregate t:=any(this)
      | values {o:1, s:t} )
    ( from '$D/meq/css-capitale-nationale.jsonl' | aggregate d:=collect(cs_d(geometry))
      | values {o:2, s:cs_path('lim', '', join(d, ' '))} )
    ( from '$T/ellipses.bsup' | aggregate d:=collect(cs_path(f'ell e{k(g)}', '', cs_d(geometry)))
      | values {o:3, s:join(d, '')} )
    ( from '$T/schools.bsup' | sort secondary | aggregate d:=collect(cs_dot(f'p p{k(css)}', cs_px(frame(), lon, lat), secondary ? 3.4 : 2.2))
      | values {o:7, s:concat(cs_close(frame()), join(d, ''))} )
    ( from '$T/ellipses.bsup' | aggregate d:=collect(cs_dot('ctr', cs_px(frame(), lon, lat), 3.6)) | values {o:8, s:join(d, '')} )
    ( from '$D/meq/css-capitale-nationale.jsonl' | aggregate d:=collect(cs_path(f'land t{k(code)}', '', cs_d(geometry))), e:=collect(cs_d(geometry))
      | values {o:11, s:concat('<rect class=\"bg\" x=\"', cs_n(inset().left - 4.0), '\" y=\"', cs_n(inset().top - 4.0), '\" width=\"',
                              cs_n(inset().w + 8.0), '\" height=\"', cs_n(inset().h + 8.0), '\" rx=\"4\"/>',
                              cs_open(inset(), 'm6i'), join(d, ''), cs_path('lim', '', join(e, ' ')))} )
    ( from '$T/ellipses.bsup' | aggregate d:=collect(cs_path(f'ell e{k(g)}', '', cs_d(geometry)))
      | values {o:12, s:concat(join(d, ''), cs_close(inset()))} )
    ( from '$T/schools.bsup' | sort secondary
      | aggregate d:=collect(cs_dot(f'p p{k(css)}', cs_px(inset(), lon, lat), secondary ? 4.0 : 2.6))
      | values {o:13, s:concat('<g clip-path=\"url(#m6i)\">', join(d, ''))} )
    ( from '$T/ellipses.bsup' | aggregate d:=collect(cs_dot('ctr', cs_px(inset(), lon, lat), 4.0))
      | values {o:14, s:concat(join(d, ''), '</g>',
                              cs_scale(inset(), inset().left + 10.0, inset().top + inset().h - 10.0, 5000.0, '5 km'),
                              cs_text(inset().left + 8.0, inset().top + 16.0, 'lab halo', 'Québec City'))} )
    ( values {o:15, s:concat('<rect class=\"ibox\" x=\"', cs_n(cs_px(frame(), IBOX[0], IBOX[3])[0]), '\" y=\"', cs_n(cs_px(frame(), IBOX[0], IBOX[3])[1]),
                            '\" width=\"', cs_n(cs_px(frame(), IBOX[2], IBOX[1])[0] - cs_px(frame(), IBOX[0], IBOX[3])[0]), '\" height=\"',
                            cs_n(cs_px(frame(), IBOX[2], IBOX[1])[1] - cs_px(frame(), IBOX[0], IBOX[3])[1]), '\"/>')} )
    ( from '$D/meq/css-capitale-nationale.jsonl' | values {...this, side:'c'}
      | join (from '$T/ellipses.bsup') as {c, e} on c.code == e.g
      | values {i:k(c.code), name:short(c.name), n:e.n, sx:e.sigma_x / 1000.0, sy:e.sigma_y / 1000.0}
      | values {o:20, s:concat(
          cs_keydot(KX[i], frame().top + frame().h + 24.0, f'p p{i}', name),
          cs_text(KX[i] + 20.0, frame().top + frame().h + 39.0, 'f',
                  f'{n} schools, {round(2.0 * sx)} × {round(2.0 * sy)} km'))} )
    ( values {o:21, s:concat(
          cs_keydot(16.0, frame().top + frame().h + 64.0, 'ctr', 'Mean centre (spatial.mean_center)'),
          cs_key(226.0, frame().top + frame().h + 64.0, 'ell', '', 'Standard deviational ellipse'),
          cs_dot('p pg', [433.0, frame().top + frame().h + 60.0], 2.2),
          cs_text(442.0, frame().top + frame().h + 64.0, '', 'Elementary'),
          cs_dot('p pg', [520.0, frame().top + frame().h + 60.0], 3.4),
          cs_text(530.0, frame().top + frame().h + 64.0, '', 'Secondary'),
          cs_scale(frame(), 620.0, frame().top + frame().h + 64.0, 25000.0, '25 km'),
          cs_foot(16.0, frame().top + frame().h + 88.0, [
            'Schools and territories: Localisation des établissements d’enseignement du réseau scolaire au Québec, Ministère de l’Éducation and',
            'Ministère de l’Enseignement supérieur (Government of Québec), via Données Québec, CC BY 4.0. Accessed 2026-12-25. Location and level only.',
            'Ellipse sizes: twice sigma (aspace); public French-language schools of preschool, elementary or secondary level.']),
          '</svg>')} )
  | aggregate s:=collect(this) | values concat(
      cs_head(760, round(frame().top + frame().h + 128.0)::int64,
              'Where the schools of each school service centre are, Capitale-Nationale',
              'Mean centre and standard deviational ellipse of the schools of each centre (spatial.std_ellipse)',
              '.water{fill:#ecebe6}.t0,.p0,.e0{fill:#7c4dcc;stroke:#7c4dcc}.t1,.p1,.e1{fill:#d9480f;stroke:#d9480f}.t2,.p2,.e2{fill:#1c7ed6;stroke:#1c7ed6}.t3,.p3,.e3{fill:#2b8a3e;stroke:#2b8a3e}.t4,.p4,.e4{fill:#c2255c;stroke:#c2255c}.land{fill-opacity:.10;stroke:none}.p{stroke:#ffffff;stroke-width:.8}.pg{fill:#8c8c8c}.ell{fill:none !important;stroke-width:2.2;vector-effect:non-scaling-stroke}.key.ell{stroke:#59606a;stroke-width:1.5}.ctr{fill:#191919;stroke:#ffffff;stroke-width:1.5}.ibox{fill:none;stroke:#59606a;stroke-width:1;stroke-dasharray:3 2}',
              '.water{fill:#222220}.land{fill-opacity:.16}.p{stroke:#191919}.ctr{fill:#ffffff;stroke:#191919}.key.ell{stroke:#b4bac1}.ibox{stroke:#b4bac1}.t0,.p0,.e0{fill:#9d7ee6;stroke:#9d7ee6}.t1,.p1,.e1{fill:#f0743d;stroke:#f0743d}.t2,.p2,.e2{fill:#4dabf7;stroke:#4dabf7}.t3,.p3,.e3{fill:#51b867;stroke:#51b867}.t4,.p4,.e4{fill:#e64980;stroke:#e64980}'),
      cs_open(frame(), 'm6'), join([unnest s | sort o | values s], ''))"
