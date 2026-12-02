#!/usr/bin/env python3
"""Prépare le pack audio embarqué dans l'appli Android.

    python3 tool/pack_embarque.py [racine_pack]
    python3 tool/pack_embarque.py --web build/web [racine_pack]

Copie les fichiers du pack et son manifeste dans le module Play Asset Delivery
`android/destiny_pack` (livré à l'installation, avec l'appli, mais hors de la
limite de 200 Mo du module de base). Les mêmes règles que l'import de l'appli :

- « Musiques Destiny » : toutes les musiques, sous-dossiers compris ; quand
  « X.mp3 » et « X.m4a » sont côte à côte, seul le MP3 est pris ;
- « Bruitages » : à plat. Seuls les fichiers posés à sa racine et dont le nom
  commence comme un son du manifeste (champ « debut » : « Destiny 2 Thriller »,
  « Survivants 1 », « Cloche de fin d'exercice »…) sont pris. Les sous-dossiers
  (dont « _to_delete ») et les autres fichiers (la copie du Storm) sont
  ignorés. Rien n'est écrit en dur : le contenu réel du dossier est lu.

Les fichiers sont renommés (`f/<empreinte>.<ext>`) : pas d'accent ni d'espace
dans les chemins des assets. `index.json` fait le lien chemin du pack → fichier.
Le dossier produit n'est pas versionné (gros binaires) : sans lui, l'appli se
construit sans pack embarqué.

Avec `--web <build/web>`, le pack va dans `<build/web>/assets/assets/pack`
(là où l'appli web lit ses assets), et les .ogg sont convertis en .m4a :
Safari, sur iPhone, ne lit pas toujours l'Ogg.

Si [racine_pack] est un pack déjà préparé (il contient `index.json`, comme
celui d'Android), on part de lui au lieu du NAS :

    python3 tool/pack_embarque.py --web build/web android/destiny_pack/src/main/assets/flutter_assets/assets/pack
"""

import hashlib
import json
import os
import shutil
import subprocess
import sys
import unicodedata

ICI = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[1:]
WEB = None
if ARGS[:1] == ["--web"]:
    WEB = ARGS[1]
    ARGS = ARGS[2:]
PACK = ARGS[0] if ARGS else "/Volumes/ShikaZero/Spectacle"
if WEB:
    SORTIE = os.path.join(WEB, "assets", "assets", "pack")
else:
    SORTIE = os.path.join(ICI, "..", "android", "destiny_pack", "src", "main", "assets",
                          "flutter_assets", "assets", "pack")
MUSIQUES = "Musiques Destiny"
BRUITAGES = "Bruitages"
A_EFFACER = "_to_delete"
AUDIO = {".mp3", ".m4a", ".ogg", ".wav", ".aac", ".flac", ".opus"}
MANIFESTE = "Pack audio DestinyStory/destiny_audio_manifest.json"


def nfc(s):
    return unicodedata.normalize("NFC", s)


def est_audio(nom):
    return not nom.startswith("._") and os.path.splitext(nom)[1].lower() in AUDIO


def sans_doublons_mp3(chemins):
    """Retire le .m4a (ou autre) d'un fichier qui a son MP3 dans le même dossier."""
    def souche(c):
        return os.path.splitext(nfc(c))[0].lower()
    mp3 = {souche(c) for c in chemins if c.lower().endswith(".mp3")}
    return [c for c in chemins if c.lower().endswith(".mp3") or souche(c) not in mp3]


def debuts_des_sons():
    """Les débuts de nom des sons des rituels, lus dans le manifeste du pack."""
    m = os.path.join(PACK, MANIFESTE)
    if not os.path.isfile(m):
        sys.exit(f"Manifeste introuvable : {m}")
    sons = json.load(open(m, encoding="utf-8")).get("sons", {})
    return [nfc(v["debut"]).lower() for v in sons.values() if isinstance(v, dict) and v.get("debut")]


def fichiers():
    trouves = []
    for racine, dossiers, noms in os.walk(os.path.join(PACK, MUSIQUES)):
        dossiers[:] = [d for d in dossiers if nfc(d) != A_EFFACER]
        rel = os.path.relpath(racine, PACK).replace(os.sep, "/")
        trouves += [nfc(f"{rel}/{n}") for n in noms if est_audio(n)]
    debuts = debuts_des_sons()
    dossier = os.path.join(PACK, BRUITAGES)
    if os.path.isdir(dossier):
        for n in os.listdir(dossier):
            if os.path.isfile(os.path.join(dossier, n)) and est_audio(n) \
                    and any(nfc(n).lower().startswith(d) for d in debuts):
                trouves.append(nfc(f"{BRUITAGES}/{n}"))
    return sorted(sans_doublons_mp3(trouves))


def depuis_pack_prepare():
    """Le pack web à partir d'un pack déjà préparé (sans le NAS)."""
    source = os.path.abspath(PACK)
    index = json.load(open(os.path.join(source, "index.json"), encoding="utf-8"))["fichiers"]
    if os.path.abspath(SORTIE) == source:
        sys.exit("La source et la sortie sont le même dossier.")
    if os.path.isdir(SORTIE):
        shutil.rmtree(SORTIE)
    os.makedirs(os.path.join(SORTIE, "f"))
    table = {}
    total = 0
    for rel, nom in index.items():
        src = os.path.join(source, nom)
        convertir = WEB is not None and nom.lower().endswith(".ogg")
        cible_nom = nom[:-4] + ".m4a" if convertir else nom
        cible = os.path.join(SORTIE, cible_nom)
        if convertir:
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-vn", "-c:a", "aac", "-b:a", "128k", "-ar", "44100", cible],
                           check=True)
        else:
            shutil.copyfile(src, cible)
        total += os.path.getsize(cible)
        table[rel] = cible_nom
    with open(os.path.join(SORTIE, "index.json"), "w", encoding="utf-8") as f:
        json.dump({"fichiers": table}, f, ensure_ascii=False)
    m = os.path.join(source, "destiny_audio_manifest.json")
    if os.path.isfile(m):
        shutil.copyfile(m, os.path.join(SORTIE, "destiny_audio_manifest.json"))
    print(f"{len(table)} fichiers ({total / 1e6:.0f} Mo, depuis {os.path.normpath(source)}) → {os.path.normpath(SORTIE)}")


def main():
    if os.path.isfile(os.path.join(PACK, "index.json")):
        return depuis_pack_prepare()
    if not os.path.isdir(PACK):
        sys.exit(f"Pack introuvable : {PACK} (le NAS est-il monté ?)")
    liste = fichiers()
    if not liste:
        sys.exit("Aucun fichier audio dans le pack.")
    if os.path.isdir(SORTIE):
        shutil.rmtree(SORTIE)
    os.makedirs(os.path.join(SORTIE, "f"))
    table = {}
    total = 0
    for rel in liste:
        ext = os.path.splitext(rel)[1].lower()
        convertir = WEB is not None and ext == ".ogg"
        nom = "f/" + hashlib.sha1(rel.encode("utf-8")).hexdigest()[:16] + (".m4a" if convertir else ext)
        source = os.path.join(PACK, unicodedata.normalize("NFD", rel))
        if not os.path.isfile(source):
            source = os.path.join(PACK, rel)
        cible = os.path.join(SORTIE, nom)
        if convertir:
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", source, "-vn", "-c:a", "aac", "-b:a", "128k", "-ar", "44100", cible],
                           check=True)
        else:
            shutil.copyfile(source, cible)
        total += os.path.getsize(cible)
        table[rel] = nom
    with open(os.path.join(SORTIE, "index.json"), "w", encoding="utf-8") as f:
        json.dump({"fichiers": table}, f, ensure_ascii=False)
    m = os.path.join(PACK, MANIFESTE)
    if os.path.isfile(m):
        shutil.copyfile(m, os.path.join(SORTIE, "destiny_audio_manifest.json"))
    print(f"{len(table)} fichiers ({total / 1e6:.0f} Mo) → {os.path.normpath(SORTIE)}"
          + ("" if os.path.isfile(m) else " (sans manifeste)"))


if __name__ == "__main__":
    main()
