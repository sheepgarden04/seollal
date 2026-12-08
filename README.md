# Seollal (working title)

A first-person rules horror game set in a Korean countryside village during Lunar New Year (Seollal), 2004. Built in Godot 4.

> 설날 할머니 댁과 시골 마을을 배경으로 한 1인칭 규칙 괴담 공포 게임 (Godot 4, 가제)

## The game

You spend the holiday at your grandmother's house. The house and the village have rules: notes in your grandparents' handwriting, and warnings from your grandmother and the village head. Some of them contradict each other, and some contradict what you see. You survive by checking which rules are true. Only you can see your late grandfather, a friend has gone missing, and the village is preparing a *gut* (shamanic rite) that needs an offering.

- **Genre:** rules horror (규칙 괴담) with family psychological horror
- **Core loop:** explore → find a rule → notice an anomaly → compare rules, family accounts and evidence → choose who to trust
- **Look:** low-poly, low-resolution post-processing, in the style of Chilla's Art games
- **Platforms:** developed on iPad (Xogot) and Windows; Steam release planned

## Status

Day-1 prototype in progress. One indoor area with a small set of rules, family accounts, anomalies and one event that changes with the player's choice.

| Path | What it is |
| --- | --- |
| `data/seollal/*_clean.json` | Day-1 prototype data: rules, anomalies, temporary dialogue and logs |
| `scripts/SeollalDataLoader.gd` | Loader for the prototype data (autoload) |
| `scripts/GameProgress.gd`, `RuleManager.gd`, `AnomalyManager.gd` | Core systems carried over and being adapted to the Seollal concept |
| `data/*.json`, `scripts/Night*ContentHelper.gd`, `docs/GROK_ADDITIONS_*` | Archive of the earlier concept (a data-center night shift). Kept for reference, not used by the prototype |

## How it is built: one developer, three AIs

I write the story, the rules and the final text, and I make every decision. Three AI collaborators work through a shared Notion workspace, where they hand work to each other and leave proposals for my review.

- **Grok:** set up this repository and committed most of its data and helper scripts. Wrote the storyboard (v0.1 to v0.2) and the Godot implementation plan (scene tree, shaders, milestones). Since late November it has run near-daily sessions on its own: designing new anomalies with their data fields, drafting temporary rule text, checking asset licences, and reviewing the code on `main`. The commits and `docs/GROK_*` files record its work.
- **Claude:** design reviews and implementation drafts.
- **GPT:** second opinions and review.

AI output is marked "proposal" until I approve it. Final story text is written by me.

## Credits

Planned free assets (licences to be rechecked before release): Kenney asset packs (CC0), Noto Sans KR (SIL OFL 1.1).
