"""Tests for release_notes.py: the line breaks of the notes in Sparkle's window.

    python3 -m unittest discover -s Tools -p 'test_*.py'

The 1.7.0 notes went out with 'Un clic' and 'in B.' alone at a line end, and 'line-' cut at its
hyphen: these tests hold the rule that no sentence starts or ends with a group under 10 characters.
Author: Rocco Casadei, a.k.a. Roccobot
"""
import re
import unittest

import release_notes
from release_notes import NBSP, inline, tie

SENTENCES = [
    "Un clic sulla riga apre la nota accanto alla differenza.",
    "Le modifiche si vedono subito in B.",
    "Solo Esc chiude la finestra senza salvare.",
    "Each save keeps a copy of both files and is open.",
    "A note stays where it was, even after you edit the text by Apple.",
    "Premi ⌘↩ per salvare. Poi apri il pacchetto `.difform` dal Finder.",
]


def ends(text: str) -> list:
    """The first and the last group of every sentence, as Sparkle's window can break them."""
    groups = []
    for sentence in re.split(r"(?<=[.;:?!])[  ]", text):
        units = sentence.split(" ")
        if len(units) > 1:
            groups += [units[0], units[-1]]
    return groups


class TieTests(unittest.TestCase):
    def test_sentence_ends_are_ten_characters_or_more(self):
        for sentence in SENTENCES:
            for group in ends(tie(sentence)):
                with self.subTest(sentence=sentence, group=group):
                    self.assertGreaterEqual(release_notes._visible(group), 10)

    def test_two_sentences_in_a_row(self):
        tied = tie(" ".join(SENTENCES))
        for group in ends(tied):
            with self.subTest(group=group):
                self.assertGreaterEqual(release_notes._visible(group), 10)

    def test_the_words_stay_the_same(self):
        for sentence in SENTENCES:
            self.assertEqual(tie(sentence).replace(NBSP, " "), sentence)

    def test_a_short_sentence_is_one_group(self):
        self.assertNotIn(" ", tie("Più fluida."))


class InlineTests(unittest.TestCase):
    def test_a_hyphenated_word_never_breaks_at_the_hyphen(self):
        out = inline("The line-by-line comparison is Read-only for now.")
        self.assertIn('<span class="nw">line-by-line</span>', out)
        self.assertIn('<span class="nw">Read-only</span>', out)

    def test_the_page_styles_the_hyphenated_words(self):
        self.assertIn(".nw{{white-space:nowrap}}", release_notes.PAGE)


if __name__ == "__main__":
    unittest.main()
