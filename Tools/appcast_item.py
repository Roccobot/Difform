"""Prints the appcast entry of a release of the full version, for Difform/appcast.xml of the site.

    python3 Tools/appcast_item.py <version> <build> '<sign_update output>'

`make release` calls it after the notarized zip is ready. The sign_update output is the zip's EdDSA
signature and its length, as Sparkle's tool prints them (sparkle:edSignature="..." length="...").
The zip is the asset of the GitHub release v<version>, where Release.md says to publish it; the
release notes are the two pages Tools/release_notes.py writes for Difform/notes/ of the site.
Author: Rocco Casadei, a.k.a. Roccobot
"""
import re
import sys
from email.utils import formatdate

REPO = "https://github.com/Roccobot/Difform"
MINIMUM_SYSTEM = "26.0"
# The release notes as pages of the site, one per language (Tools/release_notes.py): Sparkle shows
# the one of the Mac's language, English otherwise.
NOTES = "https://roccobot.github.io/Difform/notes"


def item(version: str, build: str, signature: str) -> str:
    found = re.fullmatch(r'\s*sparkle:edSignature="([A-Za-z0-9+/=]+)"\s+length="(\d+)"\s*', signature)
    if not found:
        raise SystemExit(f"Not a sign_update output: {signature!r}")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version) or not build.isdigit():
        raise SystemExit(f"Not a three-number version and a build number: {version!r} {build!r}")
    ed_signature, length = found.groups()
    url = f"{REPO}/releases/download/v{version}/Difform-{version}.zip"
    return f"""        <item>
            <title>Difform {version}</title>
            <pubDate>{formatdate(usegmt=True)}</pubDate>
            <sparkle:version>{build}</sparkle:version>
            <sparkle:shortVersionString>{version}</sparkle:shortVersionString>
            <sparkle:minimumSystemVersion>{MINIMUM_SYSTEM}</sparkle:minimumSystemVersion>
            <sparkle:releaseNotesLink>{NOTES}/{version}-en.html</sparkle:releaseNotesLink>
            <sparkle:releaseNotesLink xml:lang="it">{NOTES}/{version}-it.html</sparkle:releaseNotesLink>
            <enclosure url="{url}" sparkle:edSignature="{ed_signature}" length="{length}" type="application/octet-stream"/>
        </item>"""


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    print(item(*sys.argv[1:]))
