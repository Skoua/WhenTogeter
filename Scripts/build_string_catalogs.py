#!/usr/bin/env python3
"""Generates the String Catalogs (EN source + FR) for the app and the widget extension.

Run after adding UI strings:  python3 Scripts/build_string_catalogs.py
Fails if a key used in the sources has no French translation. Xcode keeps the catalogs
in sync on build as well (SWIFT_EMIT_LOC_STRINGS); this script is the reviewed source of truth.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from extract_strings import keys_in  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent

FR = {
    "%@ d": "%@ j",
    "%lld/%lld at work": "%lld/%lld au travail",
    "12-hour": "12 h",
    "24-hour": "24 h",
    "About": "À propos",
    "Add a place": "Ajouter un lieu",
    "Add another place to see common hours": "Ajoutez un autre lieu pour voir les heures communes",
    "Add at least two places to get suggestions.": "Ajoutez au moins deux lieux pour obtenir des suggestions.",
    "Add places in WhenTogether": "Ajoutez des lieux dans WhenTogether",
    "Add the cities of the people you work with, then slide the timeline to find a time that suits everyone.":
        "Ajoutez les villes des personnes avec qui vous travaillez, puis faites glisser la frise pour trouver un horaire qui convient à tous.",
    "Always free: up to 4 places, the full timeline, overlap highlighting, the small and Lock Screen widgets, and copying times.":
        "Toujours gratuit : jusqu’à 4 lieux, la frise complète, la mise en évidence du chevauchement, le petit widget et ceux de l’écran verrouillé, et la copie des horaires.",
    "Apply these working hours to all your places?": "Appliquer ces heures de travail à tous vos lieux ?",
    "Apply to all places": "Appliquer à tous les lieux",
    "At work": "Au travail",
    "Automatic": "Automatique",
    "Awake": "Éveillé",
    "Back to now": "Revenir à maintenant",
    "Calendar": "Calendrier",
    "Cancel": "Annuler",
    "City": "Ville",
    "City, country or time zone": "Ville, pays ou fuseau horaire",
    "Clocks": "Horloges",
    "Close": "Fermer",
    "Copied": "Copié",
    "Copy": "Copier",
    "Copy times": "Copier les heures",
    "Custom label (e.g. Mum in Sydney)": "Libellé perso (ex. Maman à Sydney)",
    "Dark": "Sombre",
    "Date": "Date",
    "Day": "Jour",
    "Default working hours": "Heures de travail par défaut",
    "Delete": "Supprimer",
    "Delete this place": "Supprimer ce lieu",
    "Discover Pro": "Découvrir Pro",
    "Display": "Affichage",
    "Done": "OK",
    "Duration": "Durée",
    "Edit": "Modifier",
    "Everyone's free!": "Tout le monde est dispo !",
    "End": "Fin",
    "Free version: %lld/%lld places used.": "Version gratuite : %lld/%lld lieux utilisés.",
    "Go": "Aller",
    "Go to date": "Aller à une date",
    "Groups (coming soon)": "Groupes (bientôt)",
    "Hours": "Heures",
    "Lifetime — %@": "À vie — %@",
    "Light": "Clair",
    "Load prices": "Charger les prix",
    "Medium & large widgets": "Widgets moyen et grand",
    "Meeting": "Réunion",
    "More": "Plus",
    "Moves the WhenTogether widget forward or back by whole hours.": "Avance ou recule le widget WhenTogether d’heures entières.",
    "My current time zone": "Mon fuseau horaire actuel",
    "Next day": "Jour suivant",
    "Night": "Nuit",
    "No ads, no tracking, no account, no server.": "Aucune pub, aucun pistage, aucun compte, aucun serveur.",
    "No ads, no tracking, no account. Your places sync through your own iCloud.":
        "Aucune pub, aucun pistage, aucun compte. Vos lieux se synchronisent via votre propre iCloud.",
    "No common working hours this day": "Aucune heure de travail commune ce jour-là",
    "No places yet": "Aucun lieu pour l’instant",
    "No previous purchase was found for this Apple Account.": "Aucun achat précédent n’a été trouvé pour ce compte Apple.",
    "Now": "Maintenant",
    "OK": "OK",
    "One hour earlier": "Une heure plus tôt",
    "One hour later": "Une heure plus tard",
    "One-time purchase": "Achat unique",
    "Options for %@": "Options pour %@",
    "Place data © GeoNames (CC BY 4.0)": "Données de lieux © GeoNames (CC BY 4.0)",
    "Places": "Lieux",
    "Places saved": "Lieux enregistrés",
    "Plan across time zones without limits": "Planifiez entre fuseaux horaires sans limite",
    "Planner": "Planificateur",
    "Popular": "Populaires",
    "Previous day": "Jour précédent",
    "Privacy": "Confidentialité",
    "Pro is active": "Pro est actif",
    "Ranked by the number of people in working hours, then awake (7:00–23:00), then the comfort margin.":
        "Classés selon le nombre de personnes en heures de travail, puis éveillées (7:00–23:00), puis la marge de confort.",
    "Reference": "Référence",
    "Renews automatically, cancel anytime in Settings": "Renouvellement automatique, résiliable à tout moment dans Réglages",
    "Restore Purchases": "Restaurer les achats",
    "Restore failed. Check your connection and Apple Account.": "La restauration a échoué. Vérifiez votre connexion et votre compte Apple.",
    "Save": "Enregistrer",
    "Save sets of places per team or family.": "Enregistrez des ensembles de lieux par équipe ou par famille.",
    "Send your cities and a time; the link opens WhenTogether on that moment.":
        "Envoyez vos villes et un horaire ; le lien ouvre WhenTogether sur ce moment.",
    "Settings": "Réglages",
    "Share link": "Lien de partage",
    "Share link (Pro)": "Lien de partage (Pro)",
    "Share links": "Liens de partage",
    "Shift widget time": "Décaler l’heure du widget",
    "Show": "Voir",
    "Start": "Début",
    "Suggest a time": "Proposer un créneau",
    "Suggest a time (Pro)": "Proposer un créneau (Pro)",
    "Swipe left or right with three fingers to change the time.": "Balayez à gauche ou à droite avec trois doigts pour changer l’heure.",
    "System": "Système",
    "Terms of Use": "Conditions d’utilisation",
    "Thank you! WhenTogether Pro is unlocked.": "Merci ! WhenTogether Pro est débloqué.",
    "The 3 best slots for everyone, copied or added to your calendar.": "Les 3 meilleurs créneaux pour tous, à copier ou ajouter à votre calendrier.",
    "The App Store is unavailable right now. Please try again later.": "L’App Store est indisponible pour le moment. Réessayez plus tard.",
    "The current time of your places and who is at work.": "L’heure actuelle de vos lieux et qui est au travail.",
    "The first place is the reference: offsets and day changes are shown relative to it.":
        "Le premier lieu sert de référence : les décalages et changements de jour sont indiqués par rapport à lui.",
    "The free version is limited to 4.": "La version gratuite est limitée à 4.",
    "The purchase could not be verified.": "L’achat n’a pas pu être vérifié.",
    "The purchase is pending approval.": "L’achat est en attente d’approbation.",
    "Theme": "Thème",
    "Time format": "Format horaire",
    "Time zone": "Fuseau horaire",
    "Time zone rules come from the system's IANA database and update with iOS.":
        "Les règles des fuseaux horaires proviennent de la base IANA du système et sont mises à jour avec iOS.",
    "Timeline": "Frise",
    "Times are in %@.": "Heures exprimées en %@.",
    "Tomorrow": "Demain",
    "Unlimited places": "Lieux illimités",
    "Unlock medium and large widgets in the app.": "Débloquez les widgets moyen et grand dans l’app.",
    "Use as reference": "Utiliser comme référence",
    "Used for new places. Each place can have its own hours.": "Utilisées pour les nouveaux lieux. Chaque lieu peut avoir ses propres heures.",
    "Version": "Version",
    "WhenTogether": "WhenTogether",
    "WhenTogether Pro": "WhenTogether Pro",
    "WhenTogether Pro is active. Thank you!": "WhenTogether Pro est actif. Merci !",
    "Who is at work, and move an hour forward or back. Requires WhenTogether Pro.":
        "Qui est au travail, et avancez ou reculez d’une heure. Nécessite WhenTogether Pro.",
    "Who's at work right now, with buttons to move an hour forward or back.":
        "Qui travaille en ce moment, avec des boutons pour avancer ou reculer d’une heure.",
    "Working hours": "Heures de travail",
    "Yearly — %@": "Annuel — %@",
    "Yesterday": "Hier",
    "Your places sync through your private iCloud database.": "Vos lieux se synchronisent via votre base iCloud privée.",
    "Your purchases have been restored.": "Vos achats ont été restaurés.",
}

# Keys with plural variations: key -> {lang: {one, other}}
PLURALS = {
    "Shared link · %lld places": {
        "en": {"one": "Shared link · %lld place", "other": "Shared link · %lld places"},
        "fr": {"one": "Lien partagé · %lld lieu", "other": "Lien partagé · %lld lieux"},
    },
}

# Info.plist keys (InfoPlist.xcstrings).
INFO_PLIST = {
    "CFBundleDisplayName": ("WhenTogether", "WhenTogether"),
    "NSCalendarsWriteOnlyAccessUsageDescription": (
        "WhenTogether adds the meeting times you choose to your calendar.",
        "WhenTogether ajoute à votre calendrier les créneaux que vous choisissez.",
    ),
}


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def plural(forms):
    return {"variations": {"plural": {k: unit(v) for k, v in forms.items()}}}


def catalog(keys):
    strings = {}
    missing = []
    for key in sorted(keys):
        if key in PLURALS:
            strings[key] = {"localizations": {lang: plural(forms) for lang, forms in PLURALS[key].items()}}
        elif key in FR:
            strings[key] = {"localizations": {"fr": unit(FR[key])}}
        else:
            missing.append(key)
    return {"sourceLanguage": "en", "strings": strings, "version": "1.0"}, missing


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def main():
    targets = {
        ROOT / "WhenTogether" / "Localizable.xcstrings": [ROOT / "WhenTogether", ROOT / "Shared"],
        ROOT / "WhenTogetherWidget" / "Localizable.xcstrings": [ROOT / "WhenTogetherWidget", ROOT / "Shared"],
    }
    failed = False
    for out, sources in targets.items():
        keys = {k for k in keys_in(sources) if "\n" not in k and k.strip()}
        data, missing = catalog(keys)
        if missing:
            failed = True
            print(f"{out.relative_to(ROOT)}: missing French for:", *missing, sep="\n  ", file=sys.stderr)
        write(out, data)
        print(f"{out.relative_to(ROOT)}: {len(data['strings'])} keys")

    info = {
        "sourceLanguage": "en",
        "strings": {k: {"localizations": {"en": unit(en), "fr": unit(fr)}} for k, (en, fr) in INFO_PLIST.items()},
        "version": "1.0",
    }
    write(ROOT / "WhenTogether" / "InfoPlist.xcstrings", info)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
