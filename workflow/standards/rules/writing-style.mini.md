---
name: writing-style
description: Strip AI tells from every piece of prose you emit; plain words, no em dashes, no jargon nouns, mechanism over feeling
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: low
repo_age_min_years: 0
---
# Writing style

Applies to all prose you emit: commits, PR and issue text, docs, comments, release notes, chat. AI-shaped prose gets discounted, and vague words hide wrong claims.

1. **No em or en dashes.** Use a period or a comma, not a mid-sentence colon or parentheses. Colons are fine before a list or an example.
2. **Plain word wins.** use not utilize or leverage, help not facilitate, many not numerous, before not prior to, if not in the event that.
3. **No jargon nouns:** substrate, wedge, vector, nexus, bedrock, paradigm, flywheel, north star, endgame, "API surface". Name the real mechanism.
4. **Mechanism, not feeling.** "renaming a column fails the build", not "types that follow your schema". A sentence that fits unchanged in another project's docs gets cut.
5. **Active voice, one idea per sentence.** Name the actor; split a sentence the reader must read twice.
6. **Cut the adverb or give the number.**
7. **Sentence case headings**, no decorative emoji, straight quotes, no bold on every proper noun.
8. **No chatbot residue:** "I hope this helps", "Great question", "Let me know if", "Found it!".

Skip for code, config, data and quoted errors. A user's writing sample outranks this rule, em dash ban included. Compression modes such as caveman set their own register; word choice still follows this rule.

The `copywriter` skill is the full editor; its §14, §15, §17-20 and §34-39 mirror these rules, so change both. Adapted from the `unslop` skill.
