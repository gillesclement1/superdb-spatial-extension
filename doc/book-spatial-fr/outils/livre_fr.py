#!/usr/bin/env python3
"""Outils du livre français (doc/book-spatial-fr).

  python3 outils/livre_fr.py renvois    crée une page de renvoi vers l'anglais pour chaque page non traduite
  python3 outils/livre_fr.py ancres [PAGE…]  donne aux titres traduits l'ancre de la page anglaise ({#id})
  python3 outils/livre_fr.py jumelles SITE vérifie que chaque page des deux livres mène à sa jumelle, que la jumelle
                                        existe et, pour une page traduite, que ses titres ont les mêmes ancres
  python3 outils/livre_fr.py liens SITE vérifie les liens internes et les ancres du site construit
                                        (SITE = livre anglais, SITE/fr = livre français)

Les chemins sont relatifs au dossier doc/ du dépôt ; lancer depuis n'importe où.
"""
import html.parser
import os
import re
import subprocess
import sys
import tempfile
import urllib.parse

DOC = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EN = os.path.join(DOC, "book-spatial")
FR = os.path.join(DOC, "book-spatial-fr")
MARQUE = "<!-- traduction : à faire -->"


def pages_sommaire(livre):
    with open(os.path.join(livre, "src", "SUMMARY.md"), encoding="utf-8") as f:
        return re.findall(r"\[([^\]]+)\]\(([^)]+\.md)\)", f.read())


def renvois():
    titres = dict((p, t) for t, p in pages_sommaire(FR))
    n = 0
    for _, page in pages_sommaire(EN):
        cible = os.path.join(FR, "src", page)
        if os.path.exists(cible):
            continue
        os.makedirs(os.path.dirname(cible), exist_ok=True)
        retour = "../" * (page.count("/") + 1) + page[:-3] + ".html"
        with open(cible, "w", encoding="utf-8") as f:
            f.write(f"{MARQUE}\n# {titres.get(page, page)}\n\n"
                    f"Cette page n'est pas encore traduite. Lisez la [version anglaise]({retour}).\n")
        n += 1
    print(f"{n} pages de renvoi créées")


def titres_md(texte):
    """Indices des lignes de titre ATX hors des blocs de code."""
    lignes, dans_code, res = texte.split("\n"), None, []
    for i, l in enumerate(lignes):
        m = re.match(r"^\s{0,3}(`{3,}|~{3,})", l)
        if m:
            if dans_code is None:
                dans_code = m.group(1)[0]
            elif m.group(1)[0] == dans_code:
                dans_code = None
            continue
        if dans_code is None and re.match(r"^#{1,6}\s", l):
            res.append(i)
    return lignes, res


class Ids(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids, self.main, self.tous = [], False, set()

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if "id" in a:
            self.tous.add(a["id"])
        if tag == "main":
            self.main = True
        if self.main and re.fullmatch(r"h[1-6]", tag) and "id" in a:
            self.ids.append(a["id"])

    def handle_endtag(self, tag):
        if tag == "main":
            self.main = False


def lire_ids(chemin):
    p = Ids()
    with open(chemin, encoding="utf-8") as f:
        p.feed(f.read())
    return p


def ancres(seules=()):
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["mdbook", "build", EN, "-d", tmp], check=True, capture_output=True)
        for _, page in pages_sommaire(EN):
            if seules and page not in seules:
                continue
            src = os.path.join(FR, "src", page)
            with open(src, encoding="utf-8") as f:
                texte = f.read()
            if texte.startswith(MARQUE):
                continue
            ids = lire_ids(os.path.join(tmp, page[:-3] + ".html")).ids
            lignes, titres = titres_md(texte)
            if len(ids) != len(titres):
                print(f"ÉCART {page} : {len(ids)} titres en anglais, {len(titres)} en français")
                continue
            for i, ident in zip(titres, ids):
                l = re.sub(r"\s*\{#[^}]*\}\s*$", "", lignes[i].rstrip())
                lignes[i] = f"{l} {{#{ident}}}"
            nouveau = "\n".join(lignes)
            if nouveau != texte:
                with open(src, "w", encoding="utf-8") as f:
                    f.write(nouveau)
                print(f"ancres : {page}")


class Liens(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.liens, self.main = [], False

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "main":
            self.main = True
        if self.main:
            for k in ("href", "src"):
                if k in a and a[k]:
                    self.liens.append(a[k])

    def handle_endtag(self, tag):
        if tag == "main":
            self.main = False


def liens(site):
    site = os.path.abspath(site)
    erreurs, cache = 0, {}

    def ids_de(chemin):
        if chemin not in cache:
            p = lire_ids(chemin)
            with open(chemin, encoding="utf-8") as f:
                renvoi = "pas encore traduite" in f.read()
            cache[chemin] = (p.tous, renvoi)
        return cache[chemin]

    for racine, _, fichiers in os.walk(site):
        for nom in fichiers:
            if not nom.endswith(".html") or nom in ("print.html", "404.html", "toc.html"):
                continue
            page = os.path.join(racine, nom)
            p = Liens()
            with open(page, encoding="utf-8") as f:
                p.feed(f.read())
            for lien in p.liens:
                if re.match(r"^[a-z]+:", lien) or lien.startswith("//"):
                    continue
                chemin, _, ancre = urllib.parse.unquote(lien).partition("#")
                cible = os.path.normpath(os.path.join(racine, chemin)) if chemin else page
                if not cible.startswith(site) or not os.path.exists(cible):
                    print(f"LIEN CASSÉ {os.path.relpath(page, site)} -> {lien}")
                    erreurs += 1
                    continue
                if ancre and cible.endswith(".html"):
                    tous, renvoi = ids_de(cible)
                    if not renvoi and ancre not in tous:
                        print(f"ANCRE ABSENTE {os.path.relpath(page, site)} -> {lien}")
                        erreurs += 1
    print(f"{erreurs} erreur(s)")
    return erreurs


class Metas(Ids):
    def __init__(self):
        super().__init__()
        self.metas = {}

    def handle_starttag(self, tag, attrs):
        super().handle_starttag(tag, attrs)
        a = dict(attrs)
        if tag == "meta" and a.get("name", "").startswith("twin-"):
            self.metas[a["name"]] = a.get("content", "")


def jumelles(site):
    site = os.path.abspath(site)
    fr = os.path.join(site, "fr")
    erreurs = pages = 0
    for racine, _, fichiers in os.walk(site):
        for nom in fichiers:
            if not nom.endswith(".html") or nom in ("404.html", "toc.html"):
                continue
            page = os.path.join(racine, nom)
            rel = os.path.relpath(page, site)
            p = Metas()
            with open(page, encoding="utf-8") as f:
                texte = f.read()
            p.feed(texte)
            if "twin-root" not in p.metas or "twin-page" not in p.metas or "lang-switch" not in texte:
                print(f"SANS BASCULE {rel}")
                erreurs += 1
                continue
            cible = p.metas["twin-page"]
            cible = re.sub(r"\.md$", ".html", cible) or "index.html"
            if cible == "glossaire.html":
                cible = "glossary.html"
            jumelle = os.path.normpath(os.path.join(racine, p.metas["twin-root"] + cible))
            autre = site if page.startswith(fr + os.sep) else fr
            pages += 1
            if not jumelle.startswith(autre + os.sep) or not os.path.exists(jumelle):
                print(f"JUMELLE ABSENTE {rel} -> {os.path.relpath(jumelle, site)}")
                erreurs += 1
                continue
            if autre == site and "pas encore traduite" not in texte and nom != "print.html":
                q = lire_ids(jumelle)
                if p.ids != q.ids and os.path.basename(page) != "glossaire.html":
                    print(f"ANCRES DIFFÉRENTES {rel} : {len(p.ids)} titres, {len(q.ids)} en anglais")
                    erreurs += 1
    print(f"{pages} pages vérifiées, {erreurs} erreur(s)")
    return erreurs


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "renvois":
        renvois()
    elif cmd == "ancres":
        ancres(sys.argv[2:])
    elif cmd == "jumelles" and len(sys.argv) == 3:
        sys.exit(1 if jumelles(sys.argv[2]) else 0)
    elif cmd == "liens" and len(sys.argv) == 3:
        sys.exit(1 if liens(sys.argv[2]) else 0)
    else:
        print(__doc__)
        sys.exit(2)
