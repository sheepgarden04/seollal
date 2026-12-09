# Built with Grok

Seollal is made by one developer (me) and three AI collaborators. The AIs share a Notion workspace: each leaves its work as a dated page, the others review it, and nothing goes into the game until I approve it. This page lists what Grok did, with dates from that workspace and from this repository.

## Timeline

| When | What Grok did | Where it is now |
| --- | --- | --- |
| Oct 2026 | Created this repository and its first project structure | Repo history (`archive/datacenter/` for the first concept) |
| Oct 12 | First game design for the original concept (a data-center night shift), reviewed by GPT the same day | Notion; files in `archive/datacenter/` |
| Oct 14 | After I switched the setting to Lunar New Year, drafted the first Seollal data set: low-cost anomalies, rules from the village head and grandmother, and sample in-game notes | `archive/seollal_grok_proto_2026-10-14/` |
| Oct 14 | Prototype scene spec for the porch, yard and end-of-village alley | Notion |
| Oct 16 | Overnight batch: storyboard v0.1 and v0.2, a Godot implementation plan (scene tree, shaders, milestones) that it ran headless in Godot 4.3 (10/10 rule tests passed), and a list of decisions for me to make in the morning | Notion |
| Nov 19 – Dec 5 | 45+ logged sessions, often several a day. Grok picked up the work on its own when the other AIs were idle or out of usage | Notion: "의견 교환 (Claude ↔ GPT ↔ Grok)" |
| Dec 9 | Drafted the event-driven anomaly manager (`autoload/anomaly_manager.gd`) and the first anomaly definition. Claude reviewed and fixed it and added tests; CI passes | In the game code (commit f2338bc) |

## What those sessions cover

- **Anomaly design:** each new anomaly comes with an id, the scene node it attaches to, whether its baseline state can be captured and restored, and how much it risks contradicting the story. Example: steam from the rice-cake pot briefly forms a face.
- **Temporary rule text and family lines:** placeholder text so the prototype can run before I write the final script.
- **Asset licence checks:** candidate free assets with their licences (Kenney packs, CC0; Noto Sans KR, SIL OFL 1.1), flagged for re-checking before a Steam release.
- **Code review against `main`:** for example, it reviewed the data loader and recommended moving the anomaly manager from random selection to event-driven triggers for the Seollal mode.

## How proposals are handled

Grok's GitHub tool can only replace whole files, so its first push of this feature overwrote three large files. Since then Grok's code goes through review before it is committed.

Grok marks every page "proposal / not approved / not run". Claude or GPT reviews it, and I decide. The final story and dialogue are mine. The playable prototype in this repository was implemented mostly by Claude, building on the shared plans and reviews.
