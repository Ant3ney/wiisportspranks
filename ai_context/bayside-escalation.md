# Bayside escalation

Read this when tuning how shoppers react to the crew or changing security and police encounters in the two supermarket takes.

## What raises anger

- Each shopper has seeded patience, personal anger, and recent awareness. The camera can irritate one nearby shopper at a time. They must face the camera and be centered in an unobstructed shot. A centered crew member takes priority over a shopper farther from the center. Background framing and distant shots leave anger alone. [Camera checks](../gameplay/filming/framing.gd) · [Shopper reactions](../gameplay/bayside/escalation.gd)
- The base costs are 5 points for a walking bump, 11 for a hard shove, 15 for hitting an owned cart, and 14 for a witnessed shelf spill caused by the player. Fast impacts can add to the base cost. Repeat hits build anger faster, especially after a warning. Cart and shelf impacts keep their separate 1.85-second cooldown. Authored cart encounters add 6 points to the directly involved civilian. Scripted disturbances have a separate per-person contribution cap. [Contact hook](../gameplay/character_body.gd) · [Anger](../gameplay/filming/anger.gd) · [Defaults](../gameplay/filming/anger_rules.gd)
- Witnesses receive a fraction of an incident's anger if they see or hear it. Heat fades near the point of each disturbance and gives recent witnesses a small bonus on top of their personal anger. Walls shorten hearing range, and a blocked storefront separates indoor and outdoor witnesses. Some witnesses glance over. Others motion to a neighbor or ask the crew for space. [Perception and local heat](../gameplay/bayside/escalation.gd)
- The centered shot needs 1.8 seconds of notice within 2.85 meters before anger builds at 0.335 points per second. A shopper can question the shot after 7.5 seconds or object after 19 seconds. These remarks use separate timers from calls, so filming alone still takes about five minutes to reach the police threshold for an average civilian. Anger begins to fade 14 seconds after the last incident. [Defaults and role thresholds](../gameplay/filming/anger_rules.gd)

## Calls and sequence handoff

- A civilian uses a phone. Employees, managers, and guards use radios. Repeated reports share a dispatch for each service during the take. The security and police delays begin with the caller's animation, then a responder walks to the reported area and locates Dex using the supermarket floor and doors. [Dispatch](../gameplay/bayside/intervention.gd) · [Floor routes](../gameplay/bayside/authority_routes.gd)
- An interruption waits for a break when possible. The conversation runner can pause the current row cursor, beat clock, and flags. Brief complaints and security warnings release control back to the same take. An escort cancels the active scene, releases cart actions, and replaces pending choreography with the investigation, walkout, and plaza outro. The walkout progresses while the player films from elsewhere or looks away. Authority arrivals and conversations earn video views, and the alternate ending uses the regular campaign completion signal. [Conversation runner](../gameplay/filming/conversation.gd) · [Dispatch](../gameplay/bayside/intervention.gd) · [Video views](game-flow.md#bayside-video-views)
- The shared [authority script](../data/bayside/authority_dialogue.json) uses bundled recordings for each line. Shopper complaints name the cause of the disturbance and use the speaker's assigned voice. Ricky joins the authority scenes from nearby and speaks with Dex in the Level 2 plaza outro. James appears in the Level 1 outro. The police response is an investigation and escort on foot within the Bayside set. [Voice rendering](bayside-audio.md)
- Continuing after the result lets new disturbances trigger complaints and authority calls. A new call can reuse the responder from a resolved case. An escort during free play returns control to the ongoing simulation and leaves the completed take's result intact. [Dispatch](../gameplay/bayside/intervention.gd) · [Game flow](game-flow.md#ownership-and-transitions)

## Player contact and endings

- Each shopper has a temperament alongside their patience. Scene rules can assign a temperament or carried weapon by NPC ID. Hard, closely spaced bumps build pressure. Sustained sprint pressure can also count as another shove. Most shoppers react with flinches and complaints, irritable shoppers can shove back, and volatile shoppers can punch. The armed shoppers in the two takes have distinct staged endings at the highest pressure. [Physical reactions](../gameplay/bayside/player_conflict.gd) · [Level 1 rules](../data/bayside/first_day_escalation.tres) · [Level 2 rules](../data/bayside/on_your_side_escalation.tres)
- An officer gives a voiced stop order after two hard shoves or three ordinary bumps in quick succession. Standing still nearby lets the officer complete the arrest. Running starts a pursuit with visible baton swings. Three landed strikes can knock out the cameraman. Another deliberate shove after the order can trigger the fatal ending. [Response stages](../gameplay/bayside/player_conflict.gd) · [Officer dialogue](../data/bayside/authority_dialogue.json)
- Arrest, knockout, and death each add 12,000 views to the footage already captured and complete the scenario. They close the session and offer the campaign and replay actions, including when they occur during free play. [View scoring](../gameplay/filming/highlights.gd) · [Results](../game.gd)

## Tuning and testing

Each scene assigns a rules Resource in the inspector. The threshold arrays have six entries in order from watch through police call. Tune individual patience, role thresholds, contact amounts, film sensitivity, hearing, heat, decay, call chances, delays, and response limits there. The default security and police dispatch waits are 13 and 28 seconds in Level 1 and 10 and 23 seconds in Level 2, plus the caller's animation and travel. [Level 1 rules](../data/bayside/first_day_escalation.tres) · [Level 2 rules](../data/bayside/on_your_side_escalation.tres)

Press **F7** during a supermarket take in a debug build with development controls enabled. The inspector shows each NPC's temperament, bump pressure, anger, patience, awareness, local heat, and escalation tier, plus the current player confrontation and any dispatch delays.

Run the [escalation smoke test](../tests/escalation_smoke.tscn) with a fresh profile for each mode. The security mode checks camera detection, sprint contact, local witnesses, simultaneous reports, interruption and resume, and a successful walkout. The police mode checks the views earned for an officer-only approach, the voiced replacement ending, and unlock. Both check restart cleanup. The complaints mode checks that recording, body contact, cart pushes, and shelf spills trigger recorded lines. The unfilmed mode leaves the camera on the plaza and verifies both levels still unlock their successors at zero views. The conflict mode checks shopper temperaments, both armed outcomes, and the arrest, chase, and repeated-shove police endings.

~~~sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 res://tests/escalation_smoke.tscn
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 res://tests/escalation_smoke.tscn -- police
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 res://tests/escalation_smoke.tscn -- complaints
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 res://tests/escalation_smoke.tscn -- unfilmed
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 res://tests/escalation_smoke.tscn -- conflict
~~~
