# Wii Sports Pranks

## AI Context workflow

Start with the [AI Context index](ai_context/index.md). Use its routing table to read only the topics needed for the task. Follow subject indexes to the most focused document when a topic has its own directory.

Check relevant code, configuration, tests, and runtime behavior before relying on a claim. The current implementation takes precedence.

### Maintaining AI Context

Record project-specific knowledge that has been verified, will help future work, and takes effort to rediscover. Link to the evidence. Distinguish design intent from implemented behavior.

- Update the relevant leaf when behavior or requirements change. Remove invalidated facts.
- Keep each leaf focused and use a descriptive lowercase filename. Register every leaf and child index in its immediate parent index.
- Give each index a read-first instruction, a `Task | Read next | Purpose` table, and a scope note. Link directory routes to their `index.md` files.
- Validate Markdown, relative links, and parent routes after an edit. In a Git checkout, run `git diff --check` and review new files too.

Keep secrets, machine-specific paths, speculative claims, and temporary work notes out of AI Context.
