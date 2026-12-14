# Replaces inherited display names/flavor texts with generated original ones.
# Run from repo root: python -I tools/rename_content.py  (idempotent: same seed -> same names)
import csv, random

rng = random.Random(20261214)
ROMAN = ["", "I", "II", "III", "IV", "V", "VI", "VII"]
ELEM = {
    "ice": (["Frost", "Rime", "Glacial", "Pale", "Shiver", "Hoar"], ["Spire", "Shard", "Lance", "Bell", "Prism", "Fang", "Veil", "Well"]),
    "nature": (["Moss", "Thorn", "Wild", "Briar", "Fern", "Root"], ["Warden", "Snare", "Bloom", "Totem", "Grove", "Hive", "Seedpod", "Vine"]),
    "fire": (["Ember", "Cinder", "Ash", "Scorch", "Blaze", "Kiln"], ["Furnace", "Brazier", "Mortar", "Torch", "Forge", "Flue", "Censer", "Pyre"]),
    "astral": (["Star", "Lumen", "Halo", "Comet", "Zenith", "Aurora"], ["Lens", "Orrery", "Beacon", "Sigil", "Lantern", "Obelisk", "Mirror", "Choir"]),
    "darkness": (["Dusk", "Hollow", "Gloom", "Umbral", "Mire", "Grim"], ["Crypt", "Idol", "Maw", "Altar", "Shade", "Effigy", "Lurker", "Pit"]),
    "iron": (["Rivet", "Anvil", "Bolt", "Gear", "Steel", "Cog"], ["Turret", "Ballista", "Cannon", "Bulwark", "Engine", "Drill", "Press", "Rig"]),
    "storm": (["Volt", "Gale", "Thunder", "Squall", "Arc", "Tempest"], ["Coil", "Rod", "Vane", "Pylon", "Drum", "Kite", "Siren", "Spindle"]),
}
ITEM_A = ["Worn", "Gilded", "Cracked", "Humming", "Ancient", "Bright", "Bitter", "Silent", "Lucky", "Heavy", "Sly", "Rusted", "Sacred", "Wicked", "Swift", "Mended"]
ITEM_N = ["Charm", "Amulet", "Ring", "Gauntlet", "Lens", "Flask", "Banner", "Totem", "Compass", "Idol", "Quiver", "Mantle", "Tome", "Spur", "Locket", "Seal", "Horn", "Bead", "Brooch", "Talisman"]
BUILDERS = {  # keyed by builder "short name"
    "none": "Nobody", "blademaster": "Ash Smith", "queen": "Sky Rider", "adventurer": "Relic Hunter",
    "iron_maiden": "Steel Matron", "farseer": "Far Watcher", "elementalist": "Element Duke", "veteran_pilot": "Wing Courier",
    "royal_assassin": "Night Blade", "benevolent_witch": "Kind Witch", "spirit_warden": "Clan Warden", "master": "Lore Keeper",
    "fender": "Old Guard", "realist": "Plain Thinker", "arch_sorceress": "Spell Mistress", "barbarian": "War Chief",
    "panda": "Brew Monk", "naga": "Time Weaver", "goblin": "Gold Tinker", "backpacker": "Pack Rat",
    "maverick": "Lone Flame", "antagonizer": "Iron Brute",
}

def load(p):
    with open(p, encoding="utf8", newline="") as f:
        r = csv.DictReader(f); return r.fieldnames, list(r)

def save(p, fields, rows):
    with open(p, "w", encoding="utf8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields, quoting=csv.QUOTE_ALL); w.writeheader(); w.writerows(rows)

tf, texts = load("assets/texts/texts.csv")
tmap = {r["keys"]: r for r in texts}
def set_text(key, value):
    if key in tmap:
        for lang in tf[1:]:
            tmap[key][lang] = value

# Towers: one generated base name per family, tier as roman numeral.
f, towers = load("data/tower_properties.csv")
used, fam_name = set(), {}
for r in sorted(towers, key=lambda r: int(r["id"])):
    fam = r["family id"]
    if fam not in fam_name:
        adj, nouns = ELEM[r["element"]]
        while True:
            n = f"{rng.choice(adj)} {rng.choice(nouns)}"
            if n not in used: used.add(n); fam_name[fam] = n; break
    name = f"{fam_name[fam]} {ROMAN[int(r['tier'])]}".strip()
    r["name english"] = name; r["author"] = ""
    set_text(r["name"], name); set_text(r["description"], "")
save("data/tower_properties.csv", f, towers)

f, items = load("data/item_properties.csv")
used = set()
for r in items:
    while True:
        n = f"{rng.choice(ITEM_A)} {rng.choice(ITEM_N)}"
        if n not in used: used.add(n); break
    r["name english"] = n; r["author"] = ""
    set_text(r["name"], n); set_text(r["description"], "")
save("data/item_properties.csv", f, items)

# Builders: new names; keep only the mechanical part of the description (from "Tier:").
f, builders = load("data/builder_properties.csv")
for r in builders:
    n = BUILDERS[r["short name"]]
    r["name english"] = n
    set_text(r["display name"], n)
    d = tmap.get(r["description"], {}).get("en", "")
    if "Tier:" in d:
        set_text(r["description"], d[d.index("Tier:"):])
save("data/builder_properties.csv", f, builders)

save("assets/texts/texts.csv", tf, texts)
print(len(towers), "towers,", len(fam_name), "families,", len(items), "items,", len(builders), "builders renamed")
