"""The profiles of Difform's feedback document, read by feedback-build.py, the same generator as in
every DF. A profile holds what belongs to the product: its source and page, the registry of the
approved texts, where its version and its Italian texts are read (a reader of feedback-build.py and
a path), the install row, the icons and the header's title and devices. The first profile is the
one built without `--profile`."""
# Author: Rocco Casadei, a.k.a. Roccobot

PROFILES = {
    'mac': dict(
        project='Difform', source='docs/Feedback.md', output='publish/feedback.html',
        approved='docs/Labels-approved.json', version=('plist', 'Resources/Info.plist'),
        strings=('localizable', 'Resources/it.lproj/Localizable.strings'),
        strings_name='it.lproj/Localizable.strings',
        # Difform never used SlimVer: its 1.0 and 1.1 were SemVer with two numbers.
        semver_only=True,
        # The full version's GitHub releases.
        install=dict(text='Scarica Difform {version} da GitHub',
                     href='https://github.com/Roccobot/Difform/releases/latest'),
        # The app icon as the site shows it (roccobot.github.io/Difform/images/icon.png), and its
        # dark look, rendered by Icon Composer from Assets/Icon/Difform.icon at the same size
        # (ictool, rendition Dark, 512px, on a GitHub Mac: Rocco's choice Icona-01, 2026-11-30).
        # It fills its file, and its title begins with a D (feedback.css, .df-icon-snug); a shadow
        # on the dark theme only (his request of 2026-12-01).
        icons=('assets/icon.png', 'assets/icon-dark.png'), icon_class='df-icon-snug df-icon-shadow',
        # The header's title: the app's name, and its platform as marks beside it (Rocco's choice
        # Titoli-03 for Aomidori, 2026-11-02): Apple's apple and a laptop.
        title='Difform', platform='macOS', marks=['os-apple', 'device-laptop'],
        # The devices of the round, each with its key in the draft (`device` is schema 1's), its row
        # in the header and its field in the dialog.
        devices_title='Il tuo Mac',
        devices=[dict(key='device', label='Mac', edit='device-edit-mac', aria='Modifica il Mac',
                      field='Modello e versione di macOS', example='Per esempio: MacBook Pro M4, macOS 26')]),
}


# What feedback-interactive-check.py expects of each document, by the project its data name. The
# values repeat the profiles above on purpose, written apart: a check that read them from the
# profiles would agree with any mistake there.
CHECKS = {
    'Difform': dict(profile='mac', source='docs/Feedback.md', approved='docs/Labels-approved.json',
                    app_version=('plist', 'Resources/Info.plist'), semver_only=True, page_title='DF Difform',
                    edit='.device-edit-mac', ink=0.0118, devices=['Mac'],
                    install='Scarica Difform {version} da GitHub',
                    href='https://github.com/Roccobot/Difform/releases/latest'),
}
