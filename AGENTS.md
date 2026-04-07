# AGENTS.md

## Project Context

- **Stack:** Flutter · BLoC · Clean Architecture · DDD
- **Test runner:** `flutter test`
- **Commit convention:** Conventional Commits (`feat:`, `fix:`, `refactor:`, etc.)

---

## Workflow: Clarify → Design → Plan → Implement

Follow this order for any non-trivial change. Never write code before design is approved.
"Non-trivial" means: new feature, new layer/module, API contract change, or anything with unclear scope.
For genuine one-liners (typo fix, rename, obvious config tweak), skip straight to implement.

---

### Clarify

- Ask one question at a time. Prefer multiple-choice over open-ended.
- Read any shared files before asking questions they already answer.
- Goal: understand purpose, constraints, and what "done" looks like.

---

### Design

- Propose 2–3 approaches with honest trade-offs. Lead with your recommendation.
- Present in sections — get confirmation on each before continuing.
- Apply YAGNI: cut anything not needed for this change.
- End with a written design summary before moving on.

---

### Plan

Break the approved design into tasks. Each task:

- 2–5 min of work
- Named files to create or modify (exact paths)
- TDD order: failing test → confirm fail → implement → confirm pass → commit
- Commit message per task: `type(scope): description`

No need for full code in the plan — enough detail to be unambiguous.

---

### Implement

- Work one task at a time. Confirm completion before the next.
- Write complete, working code — no placeholders, no "add X here".
- DRY and YAGNI throughout.

---

## Key Rules

- One question at a time — always.
- No code before design approval — always, even for "simple" things. Simple tasks just have short designs.
- Tests first — never skip the red/green cycle.
- Commit every task — small, clean history.
