#!/usr/bin/env python3
"""Builds the curated city catalog bundled with WhenTogether (cities.json).

Source: GeoNames "cities15000" (CC BY 4.0, https://www.geonames.org).
Attribution shown in-app: "Données de lieux © GeoNames" / "Place data © GeoNames".

Input can be either:
  * the official dump:   --geonames-txt cities15000.txt --country-info countryInfo.txt
  * the geonamescache JSON mirror of the same data (PyPI package `geonamescache`):
                         --cities-json cities15000.json --countries-json countries.json

Selection (target ~500 cities):
  1. every national capital,
  2. the largest city of every IANA time zone (pop >= 50k, or any city for zones
     with an unusual offset so that e.g. Kathmandu / St. John's are present),
  3. a must-have list of well-known business hubs,
  4. then the most populated cities (at most 12 per country) until the target.

Time zone identifiers are validated against the local tz database (/usr/share/zoneinfo).
"""
import argparse
import csv
import json
import os
import sys
import unicodedata

TARGET = 500
PER_COUNTRY_CAP = 12

MUST_HAVE = {
    ("US", "San Francisco"), ("US", "Seattle"), ("US", "Boston"), ("US", "Austin"),
    ("US", "Denver"), ("US", "Miami"), ("US", "Atlanta"), ("US", "Washington"),
    ("US", "Phoenix"), ("US", "Honolulu"), ("US", "Anchorage"), ("US", "Las Vegas"),
    ("US", "San Jose"), ("US", "Portland"), ("US", "Detroit"), ("US", "Minneapolis"),
    ("CA", "Vancouver"), ("CA", "Montréal"), ("CA", "Toronto"), ("CA", "Calgary"),
    ("CA", "St. John's"), ("CA", "Halifax"), ("CA", "Winnipeg"), ("CA", "Ottawa"),
    ("AE", "Dubai"), ("SG", "Singapore"), ("HK", "Hong Kong"), ("CH", "Zürich"),
    ("CH", "Geneva"), ("NL", "Amsterdam"), ("ES", "Barcelona"), ("FR", "Lyon"),
    ("FR", "Marseille"), ("FR", "Bordeaux"), ("FR", "Toulouse"), ("FR", "Nice"),
    ("FR", "Nantes"), ("FR", "Lille"), ("FR", "Strasbourg"), ("FR", "Rennes"),
    ("FR", "Montpellier"), ("BE", "Brussels"), ("IS", "Reykjavík"), ("NZ", "Auckland"),
    ("NZ", "Wellington"), ("NZ", "Christchurch"), ("AU", "Perth"), ("AU", "Brisbane"),
    ("AU", "Melbourne"), ("AU", "Sydney"), ("AU", "Adelaide"), ("AU", "Darwin"),
    ("AU", "Hobart"), ("AU", "Canberra"), ("IN", "Bengaluru"), ("IN", "Mumbai"),
    ("IN", "Kolkata"), ("IN", "Chennai"), ("IN", "Hyderabad"), ("IN", "Pune"),
    ("IL", "Tel Aviv"), ("DE", "Munich"), ("DE", "Hamburg"), ("DE", "Frankfurt am Main"),
    ("IT", "Milan"), ("GB", "Manchester"), ("GB", "Edinburgh"), ("IE", "Dublin"),
    ("JP", "Osaka"), ("CN", "Shenzhen"), ("CN", "Guangzhou"), ("TW", "Taipei"),
    ("KR", "Seoul"), ("BR", "São Paulo"), ("BR", "Rio de Janeiro"), ("MX", "Mexico City"),
    ("AR", "Buenos Aires"), ("CL", "Santiago"), ("CO", "Bogotá"), ("PE", "Lima"),
    ("ZA", "Cape Town"), ("ZA", "Johannesburg"), ("KE", "Nairobi"), ("NG", "Lagos"),
    ("EG", "Cairo"), ("MA", "Casablanca"), ("TR", "Istanbul"), ("RU", "Moscow"),
    ("RU", "Saint Petersburg"), ("RU", "Vladivostok"), ("NP", "Kathmandu"),
    ("MM", "Yangon"), ("LK", "Colombo"), ("IR", "Tehran"), ("AF", "Kabul"),
    ("VE", "Caracas"), ("PF", "Papeete"), ("NC", "Nouméa"), ("RE", "Saint-Denis"),
    ("MQ", "Fort-de-France"), ("GP", "Les Abymes"), ("GF", "Cayenne"), ("PM", "Saint-Pierre"),
    ("YT", "Mamoudzou"), ("SN", "Dakar"), ("CI", "Abidjan"), ("CM", "Douala"),
    ("TN", "Tunis"), ("DZ", "Algiers"), ("CA", "Québec"),
}

# Common French exonyms (the app searches both the GeoNames name and these).
FRENCH_NAMES = {
    "London": "Londres", "Beijing": "Pékin", "Moscow": "Moscou", "Cairo": "Le Caire",
    "Mexico City": "Mexico", "Warsaw": "Varsovie", "Vienna": "Vienne", "Munich": "Munich",
    "Venice": "Venise", "Lisbon": "Lisbonne", "Copenhagen": "Copenhague", "Geneva": "Genève",
    "Brussels": "Bruxelles", "Athens": "Athènes", "Seoul": "Séoul", "Singapore": "Singapour",
    "Algiers": "Alger", "Tokyo": "Tokyo", "Rome": "Rome", "Milan": "Milan",
    "Florence": "Florence", "Naples": "Naples", "Turin": "Turin", "Prague": "Prague",
    "Budapest": "Budapest", "Bucharest": "Bucarest", "Sofia": "Sofia", "Belgrade": "Belgrade",
    "Zagreb": "Zagreb", "Stockholm": "Stockholm", "Helsinki": "Helsinki", "Oslo": "Oslo",
    "Reykjavík": "Reykjavik", "Edinburgh": "Édimbourg", "Dublin": "Dublin",
    "Cologne": "Cologne", "Hamburg": "Hambourg", "Frankfurt am Main": "Francfort",
    "Berlin": "Berlin", "Zürich": "Zurich", "Basel": "Bâle", "Antwerpen": "Anvers",
    "The Hague": "La Haye", "Seville": "Séville", "Barcelona": "Barcelone",
    "Saint Petersburg": "Saint-Pétersbourg", "Kyiv": "Kiev", "Istanbul": "Istanbul",
    "Jerusalem": "Jérusalem", "Tel Aviv": "Tel Aviv", "Beirut": "Beyrouth",
    "Damascus": "Damas", "Baghdad": "Bagdad", "Tehran": "Téhéran", "Riyadh": "Riyad",
    "Mecca": "La Mecque", "Kuwait City": "Koweït", "Muscat": "Mascate",
    "New Delhi": "New Delhi", "Delhi": "Delhi", "Mumbai": "Bombay", "Kolkata": "Calcutta",
    "Chennai": "Madras", "Bengaluru": "Bangalore", "Bangkok": "Bangkok",
    "Ho Chi Minh City": "Hô Chi Minh-Ville", "Hanoi": "Hanoï", "Phnom Penh": "Phnom Penh",
    "Hong Kong": "Hong Kong", "Taipei": "Taipei", "Shanghai": "Shanghai",
    "Guangzhou": "Canton", "Manila": "Manille", "Jakarta": "Jakarta",
    "Cape Town": "Le Cap", "Johannesburg": "Johannesbourg", "Addis Ababa": "Addis-Abeba",
    "Tripoli": "Tripoli", "Tunis": "Tunis", "Rabat": "Rabat", "Casablanca": "Casablanca",
    "Marrakesh": "Marrakech", "Dakar": "Dakar", "Abidjan": "Abidjan", "Kinshasa": "Kinshasa",
    "New York City": "New York", "Philadelphia": "Philadelphie",
    "New Orleans": "La Nouvelle-Orléans", "Havana": "La Havane", "Mexico": "Mexico",
    "Bogotá": "Bogota", "Lima": "Lima", "São Paulo": "São Paulo", "Brasília": "Brasilia",
    "Buenos Aires": "Buenos Aires", "Montréal": "Montréal", "Québec": "Québec",
    "Vancouver": "Vancouver", "Sydney": "Sydney", "Saint-Denis": "Saint-Denis",
    "Nouméa": "Nouméa", "Papeete": "Papeete", "Valletta": "La Valette",
    "Nicosia": "Nicosie", "Vilnius": "Vilnius", "Tallinn": "Tallinn", "Riga": "Riga",
    "Minsk": "Minsk", "Chisinau": "Chișinău", "Tbilisi": "Tbilissi", "Yerevan": "Erevan",
    "Baku": "Bakou", "Tashkent": "Tachkent", "Kabul": "Kaboul", "Kathmandu": "Katmandou",
    "Yangon": "Rangoun", "Ulaanbaatar": "Oulan-Bator", "Pyongyang": "Pyongyang",
    "Kuala Lumpur": "Kuala Lumpur", "Wellington": "Wellington", "Auckland": "Auckland",
    "Antananarivo": "Antananarivo", "Port Louis": "Port-Louis", "Luxembourg": "Luxembourg",
    "Monaco": "Monaco", "Andorra la Vella": "Andorre-la-Vieille", "Bern": "Berne",
    "Ljubljana": "Ljubljana", "Bratislava": "Bratislava"
}

AU_STATES = {"01": "ACT", "02": "NSW", "03": "NT", "04": "QLD", "05": "SA", "06": "TAS", "07": "VIC", "08": "WA"}
CA_PROVINCES = {"01": "AB", "02": "BC", "03": "MB", "04": "NB", "05": "NL", "07": "NS", "08": "ON",
                "09": "PE", "10": "QC", "11": "SK", "12": "YT", "13": "NT", "14": "NU"}


def norm(s):
    return "".join(c for c in unicodedata.normalize("NFD", s) if unicodedata.category(c) != "Mn").lower()


def load_json(cities_path, countries_path):
    cities = list(json.load(open(cities_path, encoding="utf-8")).values())
    countries = json.load(open(countries_path, encoding="utf-8"))
    capitals = {cc: v.get("capital", "") for cc, v in countries.items()}
    for c in cities:
        c["is_capital"] = False
    return cities, capitals


def load_txt(cities_path, country_info_path):
    cities = []
    with open(cities_path, encoding="utf-8") as f:
        for row in csv.reader(f, delimiter="\t", quoting=csv.QUOTE_NONE):
            if len(row) < 19:
                continue
            cities.append({
                "geonameid": int(row[0]), "name": row[1], "latitude": float(row[4]),
                "longitude": float(row[5]), "countrycode": row[8], "admin1code": row[10],
                "population": int(row[14] or 0), "timezone": row[17],
                "is_capital": row[7] == "PPLC",
            })
    capitals = {}
    if country_info_path:
        with open(country_info_path, encoding="utf-8") as f:
            for line in f:
                if line.startswith("#"):
                    continue
                parts = line.rstrip("\n").split("\t")
                if len(parts) > 5:
                    capitals[parts[0]] = parts[5]
    return cities, capitals


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cities-json")
    ap.add_argument("--countries-json")
    ap.add_argument("--geonames-txt")
    ap.add_argument("--country-info")
    ap.add_argument("--zoneinfo", default="/usr/share/zoneinfo")
    ap.add_argument("--out", required=True)
    ap.add_argument("--target", type=int, default=TARGET)
    a = ap.parse_args()

    if a.geonames_txt:
        cities, capitals = load_txt(a.geonames_txt, a.country_info)
    else:
        cities, capitals = load_json(a.cities_json, a.countries_json)

    def tz_ok(tz):
        return bool(tz) and os.path.isfile(os.path.join(a.zoneinfo, tz))

    cities = [c for c in cities if tz_ok(c["timezone"])]
    cities.sort(key=lambda c: -c["population"])

    chosen, order = {}, []

    def add(c):
        if c["geonameid"] not in chosen:
            chosen[c["geonameid"]] = c
            order.append(c)

    # 1. capitals
    by_cc_name = {}
    for c in cities:
        by_cc_name.setdefault((c["countrycode"], norm(c["name"])), c)
    for c in cities:
        if c.get("is_capital"):
            add(c)
    for cc, cap in capitals.items():
        if cap and (cc, norm(cap)) in by_cc_name:
            add(by_cc_name[(cc, norm(cap))])

    # 2. largest city per time zone
    seen_tz = set()
    for c in cities:
        tz = c["timezone"]
        if tz in seen_tz:
            continue
        seen_tz.add(tz)
        if c["population"] >= 50000:
            add(c)

    # 3. must-haves
    for cc, name in MUST_HAVE:
        c = by_cc_name.get((cc, norm(name)))
        if c:
            add(c)

    # 4. fill by population with a per-country cap
    per_cc = {}
    for c in order:
        per_cc[c["countrycode"]] = per_cc.get(c["countrycode"], 0) + 1
    for c in cities:
        if len(order) >= a.target:
            break
        if c["geonameid"] in chosen or per_cc.get(c["countrycode"], 0) >= PER_COUNTRY_CAP:
            continue
        add(c)
        per_cc[c["countrycode"]] = per_cc.get(c["countrycode"], 0) + 1

    out = []
    for c in sorted(order, key=lambda c: -c["population"]):
        entry = {
            "id": c["geonameid"],
            "name": c["name"],
            "cc": c["countrycode"],
            "tz": c["timezone"],
            "lat": round(c["latitude"], 4),
            "lon": round(c["longitude"], 4),
            "pop": c["population"],
        }
        admin = c.get("admin1code", "")
        region = None
        if c["countrycode"] == "US" and len(admin) == 2 and admin.isalpha():
            region = admin
        elif c["countrycode"] == "AU":
            region = AU_STATES.get(admin)
        elif c["countrycode"] == "CA":
            region = CA_PROVINCES.get(admin)
        if region:
            entry["region"] = region
        fr = FRENCH_NAMES.get(c["name"])
        if fr and fr != c["name"]:
            entry["names"] = {"fr": fr}
        out.append(entry)

    doc = {
        "version": 1,
        "source": "GeoNames cities15000",
        "license": "CC BY 4.0",
        "attribution": "Données de lieux © GeoNames — https://www.geonames.org",
        "cities": out,
    }
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump(doc, f, ensure_ascii=False, separators=(",", ":"))
        f.write("\n")
    zones = {c["tz"] for c in out}
    print(f"wrote {len(out)} cities covering {len(zones)} time zones to {a.out}", file=sys.stderr)


if __name__ == "__main__":
    main()
