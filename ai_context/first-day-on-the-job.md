# First Day on the Job

Read this when editing the supermarket take, its dialogue, or its filming rules. Use the [site plan](level-01-site-plan.md) for layout.

- The take starts outside with the camera facing away from Dex. An unobstructed, steady shot of his head and torso starts the intro. Encounters wait for the camera to be nearby with a clear view. After an encounter starts, looking away costs footage and the conversation keeps running. The results count encounters with at least 1.4 seconds of usable footage. The outro completes the scenario through the existing campaign save. [Level controller](../gameplay/bayside/level_01.gd) · [Framing](../gameplay/filming/framing.gd)
- Dialogue rows use `gap` relative to the previous row's end. A negative gap starts an interruption. A row can wait on a blocking cue such as `cart_contact` or use a witness flag. The player can see the two most recent active captions while speakers play from their world positions. [Dialogue data](../data/bayside/first_day_dialogue.json) · [Conversation runner](../gameplay/filming/conversation.gd)
- The Level 1 shoppers use seeded looks and independent routines. Awareness stores sight and sound separately. Nina's line changes according to what she saw in beverages. Story cues move the shopper from retrieval to reporting and bring employees in from their floor positions. [Store actors](../gameplay/bayside/shoppers.gd) · [Awareness](../gameplay/filming/awareness.gd)
- The rig modifier runs after the base animation. It handles gaze, gestures, and hand placement. The cart rolls after both of Dex's hands reach the handle. Cart collision uses the stage and player bodies. The caster meshes rotate from actual travel. Grid coordinates for the walk are in the scene markers. [Rig modifier](../gameplay/filming/performer_pose.gd) · [Cart](../gameplay/bayside/shopping_cart.gd) · [Route marks](../gameplay/bayside/level_01.tscn)

## Recording new lines

Change the dialogue data, then use [the audio rendering script](../source_assets/level_01/render_audio.py) with an authenticated ElevenLabs CLI and FFmpeg. Pass `--only <clip-id>` to replace a clip. This updates its bundled Ogg file and the mouth track derived from ElevenLabs character timings. Existing audio plays offline. Use the [Level 1 smoke test](../README.md#smoke-test) after changing blocking, timings, or conditions.
