# Blackout Glossary

This file gives the technical nouns for prose about Blackout: docs, READMEs,
commit messages, code comments, and replies about this repo. ASD-STE100 rule
1.11 says to use one technical noun for one item. This repo learned the same
rule from a bug. "Metalsmith" and "Metalsmithing" named one skill, and every
anvil recipe disappeared.

Use the noun in the first column. Do not use a noun from the last column for
the same item. An identifier in backticks, for example `npc_key` or `ItemDef`,
is not a noun here. Write it exactly as the code does.

When a new system names a new item, add a row here before the first doc uses
the name.

## Server

| Use | For | Not |
|---|---|---|
| statefeed | the package that shapes TRUE state for a player (`systems/interface/statefeed/`) | state feed, feed system |
| channel | one named stream in the statefeed, for example `char_summary` | topic, event type |
| snapshot | one payload that a channel sends | packet, update |
| emitter | a function that sends a snapshot, for example `emit_vitals` | sender, publisher |
| tick | one step of the global clock | heartbeat |
| phase | one stage inside a tick, for example FEED | stage |
| tile | one square of the tile grid. It has a tile room only while something stands there | cell, square |
| map rebuild | a run of the retired `clean_and_reload_all_maps.ps1` on the xyzgrid maps (`archive/xyzgrid-maps/`). The tile sync took its place | grid rebuild, respawn |
| shopkeep | an NPC that sells items (`ShopkeepNPC`) | shopkeeper, vendor, merchant |
| NPC def | the `NpcDef` of one NPC, one entry in a module under `world/npc_defs/` | NPC template, NPC prototype, NPC data |
| combat block | the `NpcCombat` of an NPC def. Only an NPC that can fight has one | stat block, combat profile |
| role | the typeclass of an NPC: hostile, talkative, shopkeep or Preceptor | NPC type, NPC class |
| dialogue | what an NPC speaks from: a dialogue script or a dialogue module. The `NpcDef` names it | conversation tree, dialogue menu |
| dialogue module | a dialogue as an EvMenu node tree in Python, one module in `world/npc_dialogues/` | menu module, dialogue tree |
| dialogue script | a dialogue as a `.dialogue` file that an author writes in the Dialogue tab of the Godot editor (`godot/dialogue/`) | dialogue file, dialogue resource, conversation script |
| compiled script | the JSON file that the script export makes from a dialogue script. The server reads it (`world/npc_dialogues/compiled/`) | dialogue JSON, compiled dialogue |
| script export | the step of the Godot editor that compiles each dialogue script into a compiled script (`addons/blackout_dialogue/`) | dialogue export, dialogue build |
| cue | one named start point in a dialogue script, for example `~ start` | title, label, dialogue node |
| response | one answer that a dialogue script offers the player. It is one option of the EvMenu node | choice, reply, option |
| beat | the text and the responses that the dialogue runner shows at one time. It is one EvMenu node | page, screen, dialogue node |
| dialogue runner | the code that reads a compiled script and makes each beat (`systems/gameplay/dialogue/runner.py`) | dialogue engine, interpreter |
| dialogue vocabulary | the names that a dialogue script can call, for example `quest.accept`. One name is a vocabulary entry | dialogue API, script functions |
| dialogue memory | the values that the dialogue scripts keep for one player character, each under a memory key. `memory.remember` writes one, and `memory.recall` reads it (`systems/gameplay/dialogue/memory.py`) | dialogue variable, dialogue state, flag store |
| memory key | the snake_case name of one value in the dialogue memory, for example `human_reading` | variable name, flag name |
| ware | one item kind that a shop sells, one row of `get_buy_items` | good, product |
| stock level | how many units of a ware a shop has now (`stock.level`) | inventory, supply |
| restock | the return of one unit to a ware below its `max_stock` | refill, replenish |
| endless stock | a ware with no `WareStock` rule, which never runs out | infinite stock, unlimited |
| moderator egg | the `egg` item and its staff menu | dev egg, admin tool |
| god mode | the damage-immunity flag that the moderator egg sets | godmode, invulnerability |
| family | the look an item renders with, from `ITEM_FAMILY_PRIORITY` | item type, item class |
| dossier | the summary screen of a character (`score`, `char_summary`) | character summary, character sheet |
| panel | one band of the dossier (`summary/panel_defs/`) | section, block |
| roster | the skills payload that `CHANNEL_CHAR_SKILLS` sends | skill list |
| profile | the menu that shows the dossier, skills and records of any character (`profile`, `profile_menu.py`) | inspect screen, public dossier, honours |
| PvP flag | the per-character choice that allows attacks between two players (`pvp on`, `systems/gameplay/combat/pvp.py`) | PvP mode, PvP toggle, PK flag |
| login token | the random secret that lets one device log in to one account with no password. The server keeps only its digest (`systems/core/login_tokens/`, `remember`, `resume`, `forget`) | auth token, session token, remember-me token |
| speech command | a command that speaks to the characters near the speaker: `say` or `yell` (`systems/gameplay/speech/`) | chat command, talk verb |
| reach | the rule that decides which characters hear a speech command: the say range, or the area of the speaker | earshot, hearing range, scope |
| say range | the tiles that a `say` reaches: `SAY_RADIUS` tiles on the plane of the speaker. It is the radius of the statefeed contents | hearing radius, say radius, earshot |
| listener | a character with a connected session that hears a speech command | hearer, audience member, recipient |
| moment | one game event that the server names for a client to mark, for example `task_complete` (`CHANNEL_MOMENT`, `MOMENTS`) | game event, trigger, sound event |
| status light | the dot in the nav bar of the website that shows if the game server is up, and the player count (`/status.json`, `systems/interface/serverstatus/`) | status indicator, health check, uptime badge |

## Client

| Use | For | Not |
|---|---|---|
| Godot client | the one canonical client, in `godot/` | frontend, game client |
| webclient | the retired browser client in `archive/webclient-js/`, and nothing else | web client, JS client |
| pane | one region of the Godot client UI | window, view |
| pop-up | a box that the server opens over the world pane, for example the bank (`char_popup`) | window, dialog, interface, modal |
| floating box | a box over the world pane that the player moves by its title bar and sizes by its grips: the pop-up or the world map (`FloatingBox`) | window, dialog, panel, modal |
| vault layout | the bank tabs, the order of the slots, the tab names and the placeholders of one vault (`systems/gameplay/banking/layout.py`) | bank layout, bank config |
| bank tab | one numbered group of vault slots. A tab that becomes empty disappears (`bank move`, `bank view`) | bank folder, category, page |
| main tab | tab 0 of the vault. It holds each slot that is in no other tab, and it shows every slot, grouped by tab | All tab, default tab, tab zero |
| placeholder | a vault slot that keeps its place and its tab after the last unit leaves. It uses one slot until the player releases it (`bank release`) | ghost slot, empty slot, reserved slot |
| drag mode | what a drop of one vault slot on another does: swap the two, or insert the dragged slot at the place of the other (`bank drag`, `bank swap`, `bank insert`) | rearrange mode, sort mode, move mode |
| dock | the box of the game log or of the control panel. Both are HUD elements (`%ConsoleDock`, `%PanelDock`) | window, sidebar, drawer |
| grip | the strip on an edge or a corner of a box that a drag resizes (`ResizeGrips`) | handle, resizer, border |
| HUD element | a box over the world pane that the player places in the layout editor: a dock, the minimap, the vitals, the XP drops, the hover text, the performance view, or the ability rail (`HudElements`) | widget, frame, panel, component |
| ability | one action that a player fires from the rail or by its command: today, each aura (`char_abilities`, `auras/detail.py`) | skill, power, spell, action |
| ability rail | the HUD element with one toggle for each ability, in the order of the server, each with its key (`AbilityRail`) | skill bar, action bar, hotbar, ability bar |
| ability key | the key that fires one slot of the ability rail. The client owns the table (`AbilityKeys`) | hotkey, keybind, shortcut |
| tip | the `{title, lines}` block of a feed row that a tooltip shows. The server says what a thing is, and the client draws it (`TipText`) | tooltip data, hover info, description block |
| performance view | the HUD element that draws the frame time of the client and the gap and the work of each server tick (`PerformanceView`, `blackout_tick_perf`) | perf overlay, FPS counter, debug HUD |
| layout | where each HUD element sits, and its size, opacity, scale and Shown flag (`ClientSettings.layout`) | UI config, arrangement |
| layout editor | the mode in which the player changes the layout. Options opens it (`LayoutEditor`) | edit mode, UI edit mode, unlock mode |
| layout preset | a layout that the player saved by name (`ClientSettings.layout_presets`) | profile, saved layout, template |
| anchor | the point of the pane that a HUD element keeps its distance from: a corner, an edge centre, or the centre (`HudLayout`) | pin, attach point |
| chat tab | one filter of the game log: All, Game, Combat, Local, Private, or Channel (`ChatTabs`) | chat filter, log tab |
| chat bar | the row of chat tab buttons under the input (`ChatBar`) | tab strip, chat buttons |
| chat mode | where a typed line goes: Command, or a mode that `char_chat` names, for example Say (`ChatModes`) | chat channel, talk mode |
| Command mode | the chat mode that sends a typed line as it is. The default | raw mode, normal mode |
| cue | the name of one sound that the client plays, mapped to one clip (`SoundCues`) | sound effect, SFX key |
| sound clip | one audio file under `godot/audio/` that a cue plays. "Clip" alone is also an animation of the rig | audio file, sample, SFX file |
| cue table | the file `godot/audio/cues.json`: each cue with its sound kind, sound clip and note, and the cue of each moment. `SoundCues` reads it, and the sound wizard writes it | sound table, SFX list, cue map |
| sound kind | what a cue is: a sound effect (`sfx`) today, and music later. It sets the folder, the import settings and the bus (`assets/audio/kinds.py`) | sound type, audio category |
| sound pack | one download of sound clips. It stays outside the repo, and `godot/audio/CREDITS.md` has one section for each | source, audio pack, SFX library |
| sound wizard | the `add` command of `assets.audio`: it asks the questions of "To add a sound", then copies the sound clip and writes its `.import` file, its cue and its credits row. For a track, it writes the source record, the served file, the credits row and the table row | audio wizard, sound import script |
| track | one piece of music that the client plays: one row of the track table, with its area and its unlock rule (`world/music_tracks.py`) | song, music track, tune, theme |
| track table | the file `world/tables/music_tracks.json`. The server reads it at start, and the sound wizard writes it | music table, track list, playlist |
| master | the FLAC that Nick exports for a track. Its source record is `assets/sources/music_<key>/`, and git ignores the file | original, FLAC source, stem |
| served track | the OGG of a track under `web/static/webclient/music/`. The client fetches it, as it fetches a model | music file, OGG, stream |
| music handler | the `MusicHandler` of a character, the one writer of its unlocked tracks (`systems/gameplay/music/handler.py`) | track handler, unlock handler, music manager |
| area hook | `Character._follow_area`: the compare of the area of the tile against the area that the session last saw, after each move and at login | area trigger, area watcher, border check |
| unlock line | the chat line that a new track sends: `MSG_TRACK_UNLOCKED` | unlock message, unlock notice, track toast |
| music player | the node of the Godot client that picks and plays a track (`MusicPlayer`, `godot/world/sound/music_player.gd`) | jukebox, audio player, music system |
| music mode | one of Area, Shuffle, and Single, a setting of the device (`ClientSettings.music_mode`) | play mode, playlist mode, playback mode |
| Music tab | the tab of the control panel that shows the mode, the track that plays, and the list (`MusicView`) | music pane, music panel, track list pane |
| saved login | the login token and the account name that the Godot client keeps on one device (`SavedLogin`, `user://login.cfg`) | stored credentials, remembered login, auto-login |
| free-look camera | the camera of a 3D view of the Godot editor while the right mouse button is held. W, A, S, D, Q, and E move it. Godot owns it | fly cam, freecam, fly mode |
| fly speed | the speed of the free-look camera, in metres per second: the Editor Setting `editors/3d/freelook/freelook_base_speed`. The Fly field in the toolbar of the 3D editor sets it (`FlySpeedBar`) | camera speed, freelook speed, base speed, move speed |

"Panel" and "pane" are two items. A panel is a band of the dossier on the
server. A pane is a region of the client screen. A Godot node class such as
`PanelContainer` is an identifier, so this rule does not apply to it.

## Skills and crafting

The skill framework in the Obsidian vault
(`03_Systems/Skills/Skill_Framework.md`) is the source of these nouns. It says
what each item means and which rule uses it.

| Use | For | Not |
|---|---|---|
| skill cycle | the loop Gathering → Processing → Production → Combat and Utility → Gathering | pipeline, skill tree, chain |
| category | the group a skill belongs to, for example Processing | skill type, tier, branch |
| stage | the position of an item in the skill cycle | tier, level, grade |
| gathering attempt | one roll of a gathering channel at a node, a hit or a miss (`GatheringSkill.attempt_swing`). Each attempt sends the `attempt_moment` of the skill | swing, harvest attempt, try |
| world resource | an item that a Gathering skill takes from a node | raw material, raw resource |
| crafting component | an item that a Processing skill makes, and that another recipe consumes | intermediate material, refined material |
| finished product | an item that a Production skill makes, and that no recipe consumes | finished item, finished gear, end product |
| forward pass | a recipe that takes inputs from the previous stage | normal recipe |
| same-stage pass | a Processing recipe that takes a crafting component and makes another one | treatment, second pass, sideways recipe |
| placement | an action that consumes items and makes a gathering node | planting, seeding |
| secondary XP | the smaller XP award that a second skill of the same category gets | bonus XP, synergy XP |

The tag `crafting_material` and the field `consumable_tags` are identifiers.
Write them as the code does. In prose, the item they hold is a crafting
component or a world resource.

## Combat

DESIGN-0009 named these on 09/17/2026. The important row is the first one.
"Ranged" is the OSRS skill name, and the code uses "projectile" for every
Blackout item: `PROJECTILE_COMBAT_AXES`, `projectile_strength_bonus`,
`DAMAGE_TYPE_PROJECTILE`. Write the noun the same way in prose.

| Use | For | Not |
|---|---|---|
| projectile | a shot that travels to a tile away from the shooter | ranged, missile, distance attack |
| projectile weapon | a weapon that fires ammunition, for example a shortbow | ranged weapon, gun, bow class |
| ammunition | what a projectile weapon spends per shot | ammo, projectiles, arrows |
| family | the group that matches an ammunition item to a weapon | ammo type, calibre |
| reach | how many tiles an attacker covers, from `max_range` plus the style | range, distance, radius |
| combat axes | the table naming which skills an action resolves against | skill mapping, stat map |
| combat style | one entry in a weapon's `combat_styles` table, for example snipe | stance, attack mode |
| weapon style | the manner a style fights in: accurate, aggressive, defensive, controlled | style class |
| attack type | the bonus a style reads: stab, slash, crush, light, standard, heavy | damage class |
| combat category | the group of an attack type, and the first word of each bonus key: melee or projectile (`COMBAT_CATEGORY_BY_ATTACK_TYPE`) | attack class, bonus family, damage type |
| damage type | what `at_damage` is told the hit was, for example projectile | attack type |
| grace | the ticks an attacker holds after its target leaves reach | grace period, timeout |
| leash | the tiles a chasing NPC follows before it returns | tether, aggro range |
| recovery | the chance a spent projectile drops instead of breaking | salvage, refund |
| max hit | the highest damage that one swing can roll: the top face of its damage die (`ActionResult.max_hit`). A natural 20 is the max hit of a d20 | max damage, crit, perfect hit |
| hitsplat | the damage number that the Godot client draws over a figure for one swing (`HitsplatLayer`) | damage number, damage popup, floating text, splat |
| hitsplat style | the look of one kind of hitsplat: one `.tres` file in `godot/world/hitsplats/styles/` (`HitsplatStyle`) | hitsplat theme, hitsplat skin |
| detail line | the small line under a max hit hitsplat that names the roll and a bonus or a penalty | subtitle, caption, breakdown |
| face event | the event that says two entities turn to face each other, at the start of a fight, a talk, or a trade, and at each swing of a harvest (`blackout_face`, `FacePayload`). At a gathering attempt, it also carries the gathering action | engage, aggro, target lock, look-at |
| mobile | an entity row that turns, to its step and to its fight: a character or an NPC (`EntityPool._mobile`) | mover, actor, creature |

Guns and Ballistics are skill names, so they are identifiers. Guns decides
whether a shot lands. Ballistics decides how hard it lands.

## Augmentation

DESIGN-0015 named these on 10/30/2026. The vault note
`03_Systems/Skills/Combat Skills/Augmentation_Skill.md` owns the rules, and
`docs/2026-10-27-DESIGN-0015-augmentation-skill.md` holds the plan. Every
working name is open to Nick. These are the nouns for prose about the code.

| Use | For | Not |
|---|---|---|
| Augmentation | the universal skill, in the Utility category: how much load a body carries, and for how long (`SKILL_KEY_AUGMENTATION`) | Aug, the buff skill, prayer, the combat specialty |
| augment | one effect that a player lights and puts out, and that drains Grit while it burns. Each one is a row of the augment registry | buff, prayer, implant, mod |
| Grit | the pool that each lit augment drains. Its maximum is the Augmentation level plus the pool floor (`systems/gameplay/augmentation/pool.py`) | prayer points, mana, energy, charge |
| pool floor | the Grit that a level 0 character has (`AUG_POOL_FLOOR`) | base pool, starting pool |
| drain | the Grit that a lit augment takes, as the OSRS drain counter: each tick adds the drain of each lit augment, and one point goes when the counter passes the resistance | upkeep, cost per tick, burn |
| resistance | the counter value at which one Grit point goes: a base plus a gear bonus | prayer bonus, drain resistance |
| sustain event | the one thing that a player does that gives an augment a free window | trigger, proc, refresh |
| free window | the ticks after a sustain event in which an augment adds no drain | grace period, free ticks |
| anneal | the discount on the drain of an augment that grows with its continuous activation, step by step, to a floor. A put-out resets it | ramp, commitment bonus |
| power level | the strength of one augment, from one to `AUG_POWER_LEVELS`. Power level 1 gives a part of the strength for the same part of the drain | step, tier, rank, level alone (of an augment) |
| power shift | a light of an augment that burns already, at a new power level. It rerolls a roll augment | re-step, relevel |
| flick | a swing that resolves with an augment lit for one tick, and a put-out on the next | prayer flick, tick flick |
| socket | one place in the rig that holds one augment. The sockets are the parts of the body | slot, mod slot |
| rig | the sockets of a character, and the pop-up that shows them | loadout, build screen |
| sample | an item that a graft consumes for Augmentation XP | bone, offering, specimen |
| graft | the verb that consumes a sample for Augmentation XP, anywhere, and more at the Augmentation Locus | bury, offer, implant |
| AugBot | the machine in the world that restores Grit in full with `amplify`. The object kind `restore_point` stands one up | altar, recharge station, restore point |
| Augmentation Locus | the place in the world that pays more for a graft. The object kind `locus` stands one up | clinic, altar, training facility |
| sample kind | the family of a sample: a biological sample (`bio_sample`) or a technological sample (`techno_sample`). The `sample_kind` field of the ItemDef, and a tag of the `sample` category | sample type, sample class |
| conflict group | a set of augments of which one burns at a time. A light of one puts the other out. The guard augments share one | exclusion group, overhead |
| guard augment | an augment that cuts a percentage of the incoming damage of one type, on the defender side | warden, protection prayer, block |
| modifier | an augment that changes the other lit augments, or a fact outside the action, and boosts no channel of its own. Its `modifies` field names the fact: the strength (Overclock), the regen interval (Mend), the aura radius (Reach), or the speed (Nitro) | meta augment, buff of buffs |
| roll | the strength that Overclock draws at each light, in the range of its level. The row shows it as its note | proc, random bonus |
| note | the short mark after the name of a rail row, for example the roll | badge, label |

## Exterminator

DESIGN-0012 named these on 10/06/2026. The vault note
`03_Systems/Skills/Utility_Skills/Exterminator_Skill.md` owns the rules.
Most player-facing names are TBD. These are the nouns for prose about the
code.

| Use | For | Not |
|---|---|---|
| Exterminator | the Utility skill of the task loop (`SKILL_KEY_EXTERMINATOR`) | Slayer, hunter skill |
| Preceptor | an NPC that gives a task and teaches buffs | slayer master, task master, task giver |
| task | one order from a Preceptor to kill a count of one creature type | assignment, quest, contract, job |
| creature type | a general kind of hostile NPC that a task names, for example `mutant` (`world/creature_types.py`). One NPC can have several | monster type, category, family, species |
| task kill | the death of a creature of the task type that counts on the task | slay, task credit |
| buff | a change to combat or to the task that a player picks during a task, and keeps until the task ends | boon, perk, modifier, rite |
| archetype | the mechanic of a buff, with no name and no lore, for example `accuracy_vs_type` | buff type, template |
| pick milestone | a point of task progress where the player gets one pick | checkpoint, threshold |
| banked pick | a pick that came due and that the player did not use yet | pending pick, stored pick |
| offer | the cards that one pick shows | draft, choice, roll |
| card | one buff in an offer | option, slot |
| rarity | the tier that a card rolls: Common, Rare, Epic, or Legendary. It sets the strength of the buff (`RARITIES`, `strengths`) | grade, quality, tier level |
| pick menu | the EvMenu that shows the cards to a session with no pop-up (`exterminator_pick_menu.py`) | pick screen, card menu |
| Exterminator points | the points that a completed task gives | slayer points, currency |
| streak | the count of tasks completed in a row | combo, run |
| Task Writ | the free item from a Preceptor that opens the task pop-up (`TASK_WRIT_ITEM_KEY`). Name TBD | slayer gem, task item, task scroll |
| seam buff | a buff that replaces one seam of an action, for example the damage roll | override buff, mechanic buff |
| seam conflict | a seam that a buff and an item, or two buffs, both own. The pick card warns about it (`seam_conflicts`) | clash, collision, overlap |
| damage dealer | a combatant that took HP from a victim before the death of the victim. Each one gets the task kill | contributor, attacker list, participant |
| damage record | the record of each damage dealer and its damage, on the victim (`damage_record`, `DAMAGE_RECORD_ATTR`) | threat table, hit log, damage log |
| pool | the buffs that one Preceptor teaches (`PreceptorDef.buff_pool`). Two pools can share a buff | buff list, deck, loot table |
| par time | the online time inside which a task must end for the `par_time_points` bonus (`par_seconds`) | time limit, deadline, speed target |

## 3D models

The model pipeline in `blackout/assets/`. "Recipe" is a crafting noun, so a
model file is never a recipe.

| Use | For | Not |
|---|---|---|
| source | one download in `assets/sources/`, exactly as it arrived | pack, asset, download folder |
| source record | the `source.toml` of a source: author, URL, license, file hashes | license file, SOURCE.md |
| model record | the `.toml` in `assets/models/<family>/` that says how to build one served model | recipe, manifest row, model config |
| alias | a second asset key that draws the same served model | duplicate, copy |
| model wizard | the `add` command of the model pipeline: it asks the questions of "Add a model", then writes the source and the model record | import wizard, add script, asset wizard |
| model form | the Models dock of the Godot editor (`addons/blackout_models/`) and its four JSON commands (`add-options`, `add-polyhaven`, `add-check`, `add-write`): the model wizard with no questions | model GUI, import dialog, upload window |
| model plan | the answers of one new model, which the model wizard and the model form fill: `Plan` in `assets/pipeline/plans.py`, and the plan file of the model form | import job, add request |
| export origin | the origin of the model plan for a new export of art made here. An import of the same key again replaces the file of its source. The gear editor imports through it | figure import, re-import mode |
| key list | the generated file `assets/key_list.json`: each asset key that the server names, with its owner (an `ItemDef`, an NPC def or an object kind). `key_list.py` in the statefeed writes it, and the model wizard reads it | asset list, wanted keys, key catalog |
| format script | a script that runs inside Blender for one format only, in `blender.FORMAT_SCRIPTS`: `blender_vox.py` for `.vox`. Only the digest of a model in that format reads it | importer plugin, converter script |
| fix | a correction to a bad export, baked into the served file by the build | presentation, override |
| license gate | the build's refusal of a source whose license is not allowed | license check, whitelist |
| exception | a reason in a source record that waives the license gate | override, waiver |
| local source | a source with `local = true`: git keeps its source record and ignores its files. A bought pack is one | private source, paid source, untracked source |
| served tree | `web/static/webclient/models/`, the files the client fetches | model tree, static models |
| credits box | the box in the Godot client that the Options pane opens | credits pop-up, credits window |

## Figures

DESIGN-0014 named these on 10/12/2026. The figure workbench uses the first
of them since Phase W1: figure, rig, socket, region, part, worn look, and
shape list. Phase W2 added clip list, grip, and probe, and it uses clip.
Phase W3 added item catalog, outfit, and outfit bar, and it uses slot shape
and color role. The low-poly look of 10/12/2026 added prism. Phase W4 added
figure space, figure model, reference body, hide list, fit, and figure set.
Phase W5 (10/13/2026) added palette, named color, tier, base, stance table,
clip set, and action, and it uses stance. Phase W6 (10/13/2026) added kit
part, kit group, kit, budget, and budget line. It uses finding and note as
the terrain checks do, for a figure file in place of a tile. Since
10/16/2026 the game draws each player character as a figure (DESIGN-0014
section 20), and that work added body type and figure colors. The gear
editor of 10/16/2026 (section 22) added gear editor, Gear dock, and part
editor. The cells of 10/17/2026 (section 23) added item picture. The
served model on the figure (10/17/2026, section 24) added served part,
served place, and stand-in.

| Use | For | Not |
|---|---|---|
| figure | a humanoid that the client builds from a rig, a body, and a worn record | avatar model, character mesh, doll |
| figure workbench | the editor plugin and its scene that make rigs, bodies, kit parts, the palette, and stances (`godot/addons/blackout_figure/`) | character editor, character creator |
| gear editor | the editor plugin and its scene that make the worn look of each item (`godot/addons/blackout_gear/`, DESIGN-0014 section 22) | gear tab, item editor, equipment editor |
| Gear dock | the panel of the gear editor: the items, the part editor, and the look | gear panel, gear tab |
| part editor | the tree of the parts and the shapes of one worn look, with its toolbar and its two grids (`PartEditor`). The Gear dock, the Body tab, and the Families tab hold it | shape editor, primitive editor, parts panel |
| rig | the bones, the sockets, the regions, and the slot table of one body type | skeleton file, armature |
| socket | a bone of the rig that carries gear and no body part | attach point, mount, anchor |
| region | a named group of bones whose body parts a worn item can hide | body group, geoset, body slot |
| part | one rigid mesh on one bone of a figure | piece, segment, attachment |
| worn look | the file that says how one asset key dresses a figure | attach data, gear config, item model |
| worn record | the map from slot to asset key that the server sends for one character. It holds the worn items, with the held tool over them | appearance block, outfit payload |
| held tool | the tool that a gathering channel puts in the hand of the figure, in its use slot of the worn record. A tool in the bag counts. The tool does not move (`character_figure.hold_tool`, 11/14/2026) | prop, temp equip, visual equip, shown tool |
| shape list | a part made of plain shapes in the workbench, in the vocabulary of `FamilyShapes` | primitive (the scenery noun), proxy mesh |
| slot shape | the worn look that a slot draws for an item with no worn look | placeholder, default model |
| item picture | the 3D picture of one item in a cell of the bag, the doll, or a pop-up. The served model of the item comes first. An item with no served model and with a worn look draws that look alone (`FigureLibrary.build_item`). Each other item draws its family model or its family shape. The picture is static since 11/16/2026: the item stage of each pane builds it one time and keeps it. Its picture pose gives its zoom, its offset, and its turn | icon, thumbnail, inventory model |
| picture pose | the zoom, the offset, and the turn of one item picture: a row of the look file `godot/world/look/item_pictures.json`, by the asset key (`PicturePose`, 11/16/2026). An item with no row has the default pose | icon position, icon data, picture transform, icon settings |
| picture editor | the editor plugin that sets the picture pose of each item: the Pictures tab of the main screen (`godot/addons/blackout_pictures/`) | icon editor, icon generator, icon tool |
| served part | the one part that draws the served model of an item on a figure, in place of its worn look. It holds the whole model in the unit box (`FigureLook.SERVED_PART`) | model part, held model, override part |
| served place | the bone and the place of the served part after the author moved it: the `served` row of the worn look of the item | grip override, model offset, hand place |
| stand-in | the worn look, the slot shape, or the family shape that draws while the served model of an item is not in hand. Its box gives the served part its first place | fallback look, placeholder, proxy |
| clip | one animation of the rig | anim, animation file, action |
| stance | the clip set that a `tool_type` selects | animation set, weapon pose |
| color role | the name of a surface that a worn look gives a color to | material slot, tint channel |
| clip list | the file that names the clips that the figure workbench takes from one source (`blackout/assets/figure/clips/<source_id>.json`) | animation import config, retarget recipe |
| grip | the rest rotation of a hand socket: a held item has its length along +Y of the socket | hand offset, weapon rotation |
| probe | the test item that the clearance check of the figure workbench holds in each hand | test sword, dummy weapon |
| item catalog | the generated file that gives the figure workbench each item with a slot, and each slot (`godot/addons/blackout_figure/data/item_catalog.json`) | item table, gear list, item export |
| outfit | the worn record of the figure workbench: the item that each stand wears in each slot | loadout, preview gear, test outfit |
| outfit bar | the part of the Figure dock with one cell for each slot of the outfit | slot bar, gear bar, paper doll |
| prism | the shape of a shape list that is a tapered block with flat faces (`SHAPE_PRISM`). The bodies and the slot shapes use it | block, frustum, low-poly mesh |
| figure space | the space of a figure and of a figure model: the feet at the origin, +Y up, the face to +Z | model space, rig space |
| figure model | a served model whose nodes are parts of a figure, in figure space. Its record has `color_roles = true` | worn mesh, gear model, attachment model |
| reference body | the `.glb` file of one figure in its rest pose. An author models a part over it | template body, base mesh, mannequin export |
| hide list | the regions that one worn look hides on each other look of a figure (`hides`) | mask list, hidden slots |
| fit | the place that a worn look gives one part on one body type only (`fit`) | override, body offset, variant |
| figure set | the generated file that serves each rig, each worn look, and the palette to the client (`figure.json`) | figure bundle, look database |
| palette | the file that gives each named color of a figure its color and its finish, and each color role its named color (`blackout/assets/figure/palette.json`) | color table, theme, swatch file |
| named color | one entry of the palette: a name, a color, and a finish. A worn look gives a color role a named color | swatch, tint, material color |
| tier | a worn look with a `base`: it draws the parts of that look, with its own colors | variant, recolor, skin |
| base | the worn look whose parts a tier draws (`base`) | parent look, template look |
| stance table | the file that gives each tool type its clip set (`godot/world/figure/stances.json`) | animation table, stance config |
| clip set | the clip of each action, for one stance or for a figure with no stance | animation set, clip group |
| action | what a figure does, as the key of one clip in a clip set: `idle`, `walk`, `run`, `attack`, an attack action, or a gathering action | animation state, move, pose name |
| gathering action | the action that the server names for one gathering attempt: `gather_<hands>_<skill>`, for example `gather_one_hand_cutting` (`figure_action` of `blackout_face`). A gathering action with no clip plays nothing | gather animation, chop clip, harvest motion |
| attack action | the action that the server names for one swing: `attack_<hands>_<attack type>`, for example `attack_one_hand_slash` (`figure_action` of `blackout_combat`). An attack action with no clip plays the clip of `attack` | swing animation, attack clip, motion |
| hands | how an attacker holds what it swings: `unarmed`, `one_hand`, or `two_hands`. The slot of the held weapon gives it (`attack_hands`) | grip, handedness, wield type |
| kit part | a worn look that is one choice of a character and no item: a hair shape, a head, a beard. Its file has a `kit` key | cosmetic, style, hair model |
| kit group | the name that the kit parts of one choice share: `hair`, `beard`. A character has one kit part of each kit group, or none | kit slot, style category |
| kit | the kit parts of one character: kit group -> the key of a kit part | appearance, style set, cosmetics |
| budget | a limit that the author sets in the figure workbench: the triangles of a worn look or of a body, and the triangles and the draws of a dressed figure | cap, quota, poly limit |
| budget line | the line of the Figure dock that gives the draws and the triangles of the dressed figure against the budget | cost line, status line, stats bar |
| body type | the key of one rig, and the server fact that names the rig of one player character (`body_type`, default `body_1`) | gender, sex, body model, skeleton type |
| figure colors | the color table of one player character: color role -> named color, for the roles that a character owns (`figure_colors`) | skin tone setting, tint, character palette |

## Terrain

DESIGN-0011 named these on 09/23/2026. "Tile" keeps its meaning from the
Server section, with one change: on the tile grid, a tile does not always have
a room.

| Use | For | Not |
|---|---|---|
| tile grid | the world-wide grid of heights, floor types, and walk flags | heightmap, world grid, terrain grid |
| chunk | a 64 x 64 part of the tile grid, stored in one chunk file | map square, region, sector |
| look file | one JSON file under `godot/world/look/` that holds a look of the game, with a client table as its fallback (`LookFile`) | look table, theme file, style file |
| shadow minimum | the share of the sun that still reaches a place in full shadow. One number for every area, in `area_looks.json` (`AreaLook.shadow_minimum`) | shadow floor, shade level, ambient floor |
| fallback table | the client table of a look reader, for a key with no row in its look file. An example is `AreaLook.LOOKS`. A rename on the Tables tab renames its row too (`SourceTable`) | default table, backup table |
| table file | one JSON file under `blackout/world/tables/` that holds the rows of one server table: the areas, the floor types, the wall styles, or the decor kinds. `world/table_file.py` reads it, and `TileTables` is its GDScript reader | data file, table JSON, registry file |
| Tables tab | the tab of the terrain editor that adds, saves, renames, and removes a row of a table file (`tables_panel.gd`, `TableEdits`) | table editor, rows tab, database tab |
| session file | the choices of an author between two sessions, outside the repo: `user://blackout_terrain_session.cfg` or `user://blackout_figure_session.cfg` | options file, settings file, preferences |
| paint values strip | the Floor, Area, and Wall lists above the tabs of the terrain editor, which the Paint tab and the Build tab share | paint bar, value strip |
| chunk file | the file that holds one chunk. The editor writes it, and the server reads it | map file, chunk data |
| height step | the integer unit of a corner height | height unit, elevation level |
| floor type | the named ground on a tile, for example `sand`. A row of `world/tables/floor_types.json` | ground type, underlay, terrain |
| walk flag | a bit that limits movement on a tile or across an edge | collision flag, blocker |
| area | a named part of the world, a row of `world/tables/areas.json`. The client picks fog and light by area | zone, biome, region |
| plane | one level in a stack, for example a second floor. Plane 0 is the ground. A plane below 0 is under the ground, on the same tiles (11/28/2026) | floor, level, layer, storey, basement level |
| tile room | a `TileRoom`: the Evennia room at a tile of the tile grid, which exists only while something stands there | sparse room, grid room |
| pool | the empty tile rooms that wait for the next step (`TileRooms`) | cache, free list |
| parity test | the pair of tests, one in Python and one in GDScript, that hold the two chunk file readers to the same answers | cross-check, sync test |
| semantic dump | the text that says what a chunk file means, one fact on each line. The parity test compares its digest | canonical dump, meaning file |
| object kind | the key of a placed object in a chunk file, a row of `world/object_kinds.py`. One kind for each variant, except the words of a signpost: one `signpost` kind, and each placement holds its own `text` | object type, prefab, object ID |
| sign text | the words of one `signpost` object, in the `text` of its chunk object. The terrain editor edits it | label field, caption, sign string |
| item spawn | an object of the kind `item_spawn`: it puts an item on its tile, and a new item there a number of ticks after the item leaves (`systems/gameplay/spawning/item_spawns.py`, 10/21/2026) | ground spawn, item spawner, loot spawn, pickup point |
| spawn | the item, the quantity range, and the respawn of one item spawn, in the `spawn` of its chunk object. The terrain editor edits it | spawn data, spawn settings, spawn config |
| respawn (of an item spawn) | the ticks from the time the item of a spawn leaves its tile to the next item. The respawn queue keeps the clock | respawn rate, respawn time, cooldown, timer |
| item list | the items that an item spawn may name: each `ItemDef` except a dev tool. `spawn_items.py` owns it, and `spawn_items.json` is its copy for the terrain editor | item catalog (that is the figure workbench), spawn table |
| terrain editor | the Godot editor plugin in `godot/addons/blackout_terrain/` that writes the chunk files | map editor, world editor, terrain tool |
| block | the 4 x 4 chunks that the terrain editor loads around its centre chunk | chunk window, loaded area, scene |
| brush | one tool of the terrain editor that changes the corners or tiles in a circle | tool (for a brush), stamp |
| stroke | every dab of a brush from a press to its release. One stroke is one undo entry | drag, paint pass |
| tile world | the chunk files of `world/chunks/`, loaded as one tile grid and one room index (`TileWorld`). Its rooms have the Z `tile_world` | new world, tile map, grid world |
| transition | an object kind that moves a walker to its target tile when the walker steps onto its tile | portal, warp, map link |
| pin | the mark on a tile that keeps its tile room out of the pool, for example under a chunk object | lock, anchor, sticky room |
| tile sync | the operator step that makes the objects on the tile world match the chunk files (`scripts/sync_tile_objects.py`) | map rebuild, respawn, reconcile |
| tile map | the ASCII map of the tile world that a telnet player sees (`world/tile_map.py`) | minimap, xymap |
| landmark | an object kind that names its tile and stands nothing up | marker, waypoint, POI |
| respawn point | the landmark `respawn_point`. A dead player, a new character, and a character with no tile come back on its tile | spawn point, start room, home tile |
| cutover | the operator step that moves every character to the tile world and deletes the xyzgrid maps (`scripts/move_to_tile_world.py`) | migration, map move, switchover |
| walk limit | the largest change of tile height, in height steps, that one step may climb or drop (`WALK_LIMIT`) | slope limit, max climb, step height |
| cliff | an edge between two tiles whose heights differ by more than the walk limit. No step crosses it | ledge, drop, steep edge |
| cliff face | a triangle of the ground mesh that is steeper than the walk limit. The client draws it in the cliff colour | rock face, slope face |
| line of sight (short: sight) | a clear line for a shot between two tiles: no wall and no Blocked tile stops it (`tilegrid/sight.py`) | LOS, visibility, line of fire |
| sweep | the pass that gives each empty tile room with no pin back to the pool (`tilegrid/sweep.py`) | reaper, cleanup, garbage collection |
| climb | an object kind (a ladder or stairs) that moves a walker on its tile one plane up or down. Also the command that does it. A ladder lands on the same tile. A flight lands past its top step | ladder link, stair portal, teleport |
| flight | the steps of a staircase: the run of its climb kind, in tiles, in front of the foot (`STAIRS_RUN`). The steps are Blocked | staircase span, stair run |
| foot | the tile of the way up of a flight. A walker stands on it to climb | base, bottom tile, stair start |
| landing | the tile where a climb puts the walker. For a flight, the tile past the top step, where its twin stands | arrival, top tile, exit tile |
| stairwell | the void tiles on the plane above a flight, so the floor above does not cover the steps. A wall under a stairwell tile rises to the plane above, and a wall on one is legal | stair hole, opening, shaft |
| void | the floor type `void`: a tile with no floor. Above the ground it is air. Under the ground it is solid earth. On the ground it is the stairwell of a flight from the plane below. It is always Blocked, and the client draws no ground on it | hole, gap, empty tile |
| hide roofs | the client setting that hides every plane above the plane of the player while the player is under a roof. Under the ground, the planes above a covered player hide with the setting on or off | roof toggle, x-ray |
| content check | one rule of `world/tile_checks.py` over the chunk files of a world, for example "a transition lands on an open tile". The terrain editor runs the same rules as "Check world" | validation, world lint, world test |
| finding | one content check that fails, at one tile | error, issue, violation |
| wall | a walk flag on one edge of a tile. No step and no shot crosses that edge. The client draws a slab on the edge (`WallMeshBuilder`) | fence, barrier, edge block |
| scenery | the model that the client stands on the tile of an object kind with no spawner, for example the teleporter pad of a transition. The `scenery` of the kind row names it | prop, decoration, tile prop |
| primitive | a scenery key with no model record yet, in `SCENERY_PRIMITIVES`: `ladder`, `stairs`, `hatch`, `stairs_top`, and the decor shapes `crate`, `table`, and `lamp_post`. `PropMeshBuilder` draws it as plain boxes until art arrives | placeholder, stub mesh, proxy |
| hatch | the primitive on the tile of a ladder that only leads down: a framed opening in the floor | trapdoor, hole |
| newel post | one of the two posts of the primitive `stairs_top`, on the landing of a flight, at the edge of the stairwell | banister, rail post |
| rotation | the quarter turns of a placed object in a chunk file, 0 to 3, clockwise from north. The Turn action of the terrain editor adds one | orientation, heading, angle |
| facing | the rotation of the chunk object that stood an entity up. The tile sync writes it on the entity (`FACING_ATTR`), and the statefeed sends it | direction, yaw, heading |
| look (of a chunk object) | the `look` of one placed object: its variant, its scale, its tilt, and its nudge. The tile sync writes it on the entity (`LOOK_ATTR`), and the statefeed sends it (10/16/2026) | tweak, override, per-object presentation |
| model variant | a model record with `variant_of`: a second look of a base model, served under its own key. `variants.json` lists it under its base | alternate model, skin, variation |
| auto variant | the variant choice `*` of a look. The client picks the base or one model variant from a hash of the tile | random variant, any variant |
| tilt | the `turn` of a look: degrees on three axes, over the rotation of the object | lean, extra rotation |
| nudge | the `offset` of a look: hundredths of a tile on three axes, in the frame of the tile | shift, displacement |
| preview | the asset key and the family of the entity that an object kind stands up. Only the terrain editor reads it, to draw the model on the tile | editor model, thumbnail |
| tile sync stamp | the digest of each chunk file at the last tile sync, in `blackout/server/tile_sync_state.json` | sync marker, sync log |
| link | where a transition or a climb leads. The terrain editor draws it | connection, portal line |
| ghost | the see-through copy of a plane other than the edited plane, in the terrain editor, at the ghost opacity of the World tab. The planes below and the planes above can each show as a ghost | shadow, underlay, onion skin |
| beacon | the tall mark in the terrain editor over the selected object or the tile of a finding | marker, highlight |
| structure | a building or a wall that the Build tools make from walls, floor types, planes, climbs, and roofs (DESIGN-0013) | building object, WMO, prefab |
| structure editor | the Build tab of the terrain editor | building editor, construction mode |
| wall top | the top edge of a wall: the corners of the plane above where that tile has a floor, else the height of its wall style | wall cap, wall height |
| wall style | the look of the walls of one tile, a row of `world/tables/wall_styles.json`. It sets the colour and the height with nothing above. A chunk file of format 2 holds it | wall type, wall material, wall skin |
| format 2 | the chunk file format with the wall style layer (`wall_names`, `walls`). The writer writes it only when a tile has a style other than `plain` | wall format, v2 |
| note | a content check result that warns and does not fail a test. `unreachable` gives a note | warning, soft finding |
| live check | the cheap content rules that the Build tab runs on the tiles of each gesture | instant check, validation |
| hint line | the line at the bottom of the 3D view that names the Build tool, its gesture, each modifier, and each toggle | status bar, tooltip |
| roof | the tiles of a plane above a structure that carry a roof floor type and the Blocked flag. The Roof tool shapes their corner heights | roof object, roof mesh, ceiling |
| roof floor type | a floor type with `roof` set, in `world/tables/floor_types.json`. The client draws no cliff colour on it | roof tile, roof material |
| roof shape | the rule that gives the corner heights of a roof: flat, shed, gable, hip, or pyramid (`roof_shapes.gd`) | roof type, roof style |
| eave | the edge of a roof. The roof meets the walls one plane rise above the base, and the overhang hangs lower | roof edge, roof lip |
| under a roof | a player whose tile has a floor that is not void on some plane above. "Hide roofs" hides the planes above only then | indoors, inside, covered |
| outline | the lattice that a Build tool draws before the release, at the heights of its plan. Green builds, amber builds with a warning, red refuses | ghost, preview, blueprint, hologram |
| template | a saved structure in `blackout/world/structures/<key>.json`. The Place tool writes a copy of it into the chunk files (DESIGN-0013 section 6.6) | prefab, blueprint, stamp |
| template copy | the tiles, corners, and objects that one click of the Place tool writes from a template. Nothing links it to its template | placement, instance, stamp, spawn |
| footprint | the tiles that a template covers, at the tile under the mouse of the Place tool | bounds, lot, plot |
| cover | the mark on a tile of a template that the template owns. The Place tool writes only the covered tiles | mask, used tiles |
| blend ring | the corners around a footprint that the Place tool moves part of the way to the base height | skirt, falloff, feather |
| tile selection | the tiles that the Select tool of the Build tab holds, on one plane or on several. Delete, Copy, and Move act on it | selected tiles, marquee, region |
| clipboard | the template that Ctrl+C makes from the tile selection. It lives in the editor only, until "Save as template" writes it | buffer, copy store |
| structure workbench | the terrain editor scene on scratch chunk files outside the repo, `structure_workbench.tscn`. The author builds a template there, away from the world (DESIGN-0013 Phase S6). The crafting facility keeps the word "workbench" | workbench, sandbox, prefab mode, test map |
| protect structures | the Paint tab toggle that stops a sculpt from changing a corner of a tile with a wall or with a floor above it | lock walls, freeze buildings |
| decor | an object kind of the category `decor`, a row of `world/tables/decor_kinds.json`: scenery that pins no tile room and may stand on a Blocked tile. A tile holds one decor. The Decor tool of the Build tab places it (DESIGN-0013 section 6.5) | prop, furniture, clutter |

## Maps

The two maps of the Godot client, named on 09/28/2026. The telnet map keeps
its name: tile map.

| Use | For | Not |
|---|---|---|
| minimap | the small map in the corner of the world pane (`MinimapView`) | radar, mini map, tile map |
| world map | the large map of every chunk of one plane (`WorldMapView`). The `worldmap` command sends its data | overview map, atlas, full map |
| destination marker | the red flag on the goal tile of the current walk | walk flag, click flag, waypoint |
| walk path | the tiles that the current walk still has to step on | route, trail, path line |
| map dot | a dot for a live entity on the minimap | blip, marker, pip |
| map icon | a symbol for a chunk object (a bank, a node, a transition) on either map | map marker, POI icon, map symbol |
| legend | the column of the world map that names each map icon and each marker. A click on an icon row hides that category of map icon (`WorldMapLegend`) | key, map key, guide |
| world map summary | the compact form of one chunk for the world map: one character for each tile, and its objects | map chunk, thumbnail, overview chunk |
| position readout | the tile and the plane of the player, as text on either map, for example `(20, 30), plane 0` (10/21/2026) | coords, location text, position display |
| XY button | the toggle on each map that shows or hides the position readout. One setting serves both maps | coords button, coordinates toggle |

## Movement

The walk and the run, named on 09/29/2026 (`systems/gameplay/movement/`).

| Use | For | Not |
|---|---|---|
| walk | the tiles that a character still has to step on, which the tick moves (`TileWalk`). A direction command and `goto` each start one | move queue, route, auto-walk |
| walker | a character with a walk | mover, pathing character |
| run | the toggle that moves a walker two tiles each tick, not one. Also the command that sets it | sprint, dash, fast walk |
| stride | one move of a walker across one or more tiles, with one `move_to` (`movement.stride`) | jump, multi-step, leap |
| tile skip | the rule that the middle tile of a run gets no room and no arrival hook | skipped step, pass-through |
| held key | a movement key that the player keeps down. The client sends its direction again every half tick | key repeat, hold-to-walk |
| Run button | the toggle in the top-left corner of the minimap that sends `run` | run orb, run toggle button |
| pace | the speed of one walk alone, walk or run, that `goto/walk` or `goto/run` sets with run on or off (10/20/2026). A Ctrl + left click sends it | speed override, temporary run |
| speed | the tiles that a walker moves each tick, on average: the walk or the run, plus the tile bonus, up to the speed cap (`walk.speed`, 11/14/2026) | velocity, movement speed stat |
| tile bonus | the tiles that the lit augments add to each tick of a walk or a run. A power level below the top adds a part of a tile (`rules.tile_bonus`) | speed buff, haste, extra steps |
| tile carry | the part of a tile that a walker keeps from one tick to the next. A whole tile of carry adds one tile to the stride of that tick | speed remainder, partial step |
| speed cap | the most tiles that a walker moves in one tick, with each tile bonus (`MAX_TILES_PER_TICK`). The client slides a move of this length and does not snap it | max speed, speed limit |

## Deploy

The deploy scripts in `deploy/`, named on 10/05/2026.

| Use | For | Not |
|---|---|---|
| full deploy | a run of `deploy/full_deploy.sh`. Every leg runs | complete deploy, full push |
| diff deploy | a run of `deploy/diff_deploy.sh`. A leg runs only when its inputs changed since its last run | incremental deploy, delta deploy, partial deploy |
| leg | one part of a deploy: the constants check, the server, the Godot client, or the verify | stage, step, phase |
| deploy record | the list of the inputs of one leg at its last successful run, with a SHA-256 for each file (`deploy/.deploy_state/<leg>.list`) | deploy state, deploy cache, snapshot |
| publish record | the SHA-256 of each R2 key at its last upload by `publish.sh` (`deploy/.deploy_state/r2_<bucket>.tsv`) | upload log, R2 manifest, R2 cache |
| baseline | a run of `diff_deploy.sh --baseline`. It writes the deploy records and deploys nothing | seed, mark-deployed |
