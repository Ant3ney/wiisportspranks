# Design direction

Read this when designing a scenario, adapting reference art, or extending the recording premise.

## Campaign intent

The player is Dex Daring's newly hired cameraman. Positioning and framing Dex are the central activities. The concept calls for a sunny sports-town look and simple, expressive characters. [Game concept](../source_assets/design_references/Wii_Sports_Pranks_Game_Concept.md)

The Story Mode draft follows Dex's pranks from local trouble to a dispute around the Friendship Cup. It proposes a linear campaign with skippable openings and endings. [Story Mode draft, revision 3](../source_assets/design_references/Wii_Sports_Pranks_Story_Mode_Revised_v3.md)

## Visual references

Use the guide for character proportions, environments, palette, camcorder graphics, and cover art. [Art style guide](../source_assets/design_references/Wii_Sports_Pranks_Art_Style_Guide.md)

- Dex Daring's sheet shows his red shirt, dark pants, and swept-up brown hair. [Dex character sheet](<../source_assets/character_models/Dex Daring Character Reference Sheet.png>)
- Ricky Mercer carries a grocery basket and keeps a straight face while he plays an offended shopper. [Ricky Mercer character sheet](../source_assets/character_models/Ricky%20Mercer%20Character%20Reference%20Sheet.png)
- The playable cameraman. [Low-poly cameraman sheet](<../source_assets/character_models/Low-poly cameraman reference sheet.png>)
- James Park, Dex's producer. [James Park character sheet](../source_assets/character_models/James%20Park%20%E2%80%94%20the%20producer-2.png)
- Officer Daniel Bell. [Daniel Bell character sheet](<../source_assets/character_models/Officer Daniel Bell character sheet (1).png>)
- Nina Cole wears a blonde ponytail and a magenta top with a diagonal blue stripe. [Nina Cole character sheet](<../source_assets/character_models/Nina Cole Character Reference Sheet.png>)
- Dex filming himself in the sports plaza. [Supplied title art](../source_assets/design_references/wii-sports-pranks-title-art.png)
- The main menu overlays a viewfinder on the coastal key art. [Menu key art](../assets/bayside-key-art.webp) · [Main menu](../ui/main_menu.gd)
- The supermarket concept art shows blue clerestory glazing, a red canopy, a cart sign, and an oblique view along the plaza. [Supermarket concept art](../source_assets/design_references/bayside-supermarket-concept.png)

## Current scope

The campaign catalogue supplies the current scenario order, display titles, and locations. [Campaign catalogue](../data/campaign.tres)

Level 1 starts at Bayside Supermarket and stages its encounters in cereal, beverages, and produce. Level 2 returns to the same store with Ricky and uses the pantry aisle and checkout lanes. The remaining campaign entries use the shared practice set and Dex stand-in. [Level 1 site plan](level-01-site-plan.md#the-supermarket-in-godot) · [Practice scene](../gameplay/practice_set.tscn) · [Dex stand-in](../gameplay/dex_standin.tscn)

The character rigs share a Mixamo bone map and facial shape key names. Level 1 uses the Dex, James, and Nina rigs and generates the store staff and shoppers with the modular NPC kit. [Character rig notes](../source_assets/rigged_characters/rig-notes.md) · [Cast export](../source_assets/rigged_characters/export_bayside_cast.py)
