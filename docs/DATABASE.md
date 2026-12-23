# The ingredient database

`assets/ingredients.db` is generated. Do not edit it. Edit the files in `data`,
then rebuild:

```sh
dart run tool/build_database.dart
flutter test
```

Raise `bundledDataVersion` in `lib/data/open_databases.dart` as well, or
installed apps keep their old copy.

Contents on 2026-12-22: 486 ingredients, 4,528 names and E-numbers, and 3,191
CAS numbers from Indonesia's exempt list. 158 ingredients are Halal, 259
Mashbooh (96 high risk, 163 low), 52 Haram and 17 Unknown.

## Files

- `data/sources.json`: every source, with its link and date.
- `data/ingredients.psv`: one ingredient per line.
- `data/urdu.psv`: Urdu names for voice input. Each points to a listed English
  name, so it can never carry a ruling of its own.
- `data/concerns.psv`: why each Mashbooh ingredient is doubtful, which sets its
  risk and the advice shown.
- `data/bpjph_301_2026_cas_index.tsv`: CAS number to decree entry. Used only by
  the online lookup.

```text
name | E-number | other names (;) | evidence (,) | explanation
Tartrazine | E102 | yellow 5;... | BPJPH:e1=A,MUIS=A,SMIIC24=D |
```

`@ category | text` starts a group and gives its default explanation.

## Evidence decides the status

Nobody types in a status. Each evidence code is `source:clause=position`:

| Code | The source says |
| --- | --- |
| `A` | Halal, permitted or exempt from certification |
| `C` | Halal under a condition, or only a close relative is named |
| `D` | Doubtful, or its origin must be checked |
| `H` | Haram |

`decide` in `tool/build_database.dart` applies these rules in order:

1. No evidence: **Unknown**.
2. `H` alone: **Haram**. `H` with `A` or `D` from another source: **Mashbooh**.
3. Any `D` or `C`: **Mashbooh**.
4. Only `A`: **Halal**.

## High and low risk

This split applies to Mashbooh only and never changes a status.

- **High:** the ingredient itself may be, or may contain, pig, unslaughtered
  animal material or khamr, or one authority calls it haram.
- **Low:** the sources only question how it was made (microbes, enzymes,
  solvents, carriers), or list it as doubtful without naming a haram source.

The build stops if a Mashbooh ingredient has no reason in `concerns.psv`,
except where one source clears it and the rest only add a condition or the
general OIC/SMIIC 24 mark. Those are Low.

A product takes the highest risk among its ingredients. If the others are only
low risk but one is Unknown, the product gets no risk level.

## Strict and balanced

The app ships the strict rule above. OIC/SMIIC 24 marks almost every additive
it lists as doubtful until its source is proven, baking soda included. LPPOM
attaches conditions to sugar, flour, yeast and vegetable oil. Under the strict
rule those are Mashbooh.

`--balanced` builds the alternative. It ignores a doubt that only OIC/SMIIC 24
raises, and accepts a condition, when another source clears the ingredient. It
moves 62 ingredients from Mashbooh to Halal. Two groups of tests expect the
strict rule and need changing with it.

## Main sources

| Source | Read from |
| --- | --- |
| BPJPH Decree 301/2026, Indonesia | The PDF, all 201 pages |
| MS 1500:2009, Malaysia | The PDF. A 2019 edition exists but is not free. |
| MUIS Food Additive Listing, Singapore | A stored copy. The site refused the build machine. |
| OIC/SMIIC 24:2020 | A stored copy of the Punjab Food Authority's PDF. The file was gone from their site. |
| American Halal Foundation list, LPPOM and MUI articles, Dar al-Ifta, IslamQA | Web pages |

The two stored copies were each extracted twice and compared. Check them
against the originals before release.

## Matching

Order: E-number, exact name or alias, the name without descriptions such as
"organic", alert words such as "pork" or "wine", close spelling. Alert words and
close spelling never produce Halal. A close match to a halal ingredient is shown
as Unknown with a question: "Did the label say ...?"

## Online lookup

No halal authority offers a public service that answers "is this halal?". The
app therefore never reads a ruling from a web page. It asks Wikidata what the
name means and PubChem to confirm it. If both agree, the E-number leads to a
ruling already in the database, or the CAS number leads to an entry on
Indonesia's exempt list. The result is saved on the phone. Anything else stays
Unknown. Links to LPPOM articles are shown for reading only.
