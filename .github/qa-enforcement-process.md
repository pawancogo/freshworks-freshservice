## QA Enforcement & Review Process (No CI/CD required - Incremental)

This document describes a lightweight, process-driven way to enforce the automation guidelines via PR reviews, labels, and saved replies—no CI/CD execution required. Adopt incrementally.

### Labels to create (states)
- qa:review-pending — QA review not started
- qa:changes-required — Blockers found; needs fixes
- qa:warn — Non-blocking issues present
- qa:stalled — No response after 24h
- qa:escalate — No resolution after 48h
- qa:approved — All blockers resolved; ready to merge

### PR template: QA Compliance Checklist
Add the following to your repository PR template to make authors self-verify before review.
```markdown
## QA Compliance Checklist (required)
- [ ] No hardcoded secrets, credentials, or production URLs in code/YAML files
- [ ] Business logic moved to service objects (not in Rails controllers)
- [ ] Strong parameters used in controller actions to prevent mass assignment
- [ ] Database queries optimized (no N+1 queries, proper eager loading with includes/preload)
- [ ] FactoryBot used for test data; no hardcoded test values
- [ ] RSpec tests isolated (no shared state, proper cleanup in after blocks)
- [ ] Error handling implemented in background jobs/Karafka consumers
- [ ] Environment variables used for configuration (no hardcoded environment-specific values)
- [ ] Files placed in correct directories (services in app/services/, etc.)
- [ ] Ember.js components follow data-down/actions-up pattern (no direct DOM manipulation)
```

### Reviewer workflow and SLAs (manual, consistent)
- T0 (first QA/Copilot review):
  - Apply `qa:changes-required` for blockers; `qa:warn` for non-blocking items
  - Post the “Blockers + Warnings” saved reply
- T+24h (no author response):
  - Add `qa:stalled` and post the reminder reply
- T+48h (still unresolved):
  - Add `qa:escalate` and tag the squad lead/manager
- When blockers are fixed:
  - Remove `qa:changes-required`, `qa:stalled`, `qa:escalate`, and add `qa:approved`
  - Post the approval reply with token: “QA-Approved: true”

### Saved reply templates (copy/paste)

Initial blockers/warnings (T0):
```markdown
Blockers (must fix before merge):
1) Security violation: hardcoded secrets, credentials, or production URLs in code/YAML
2) Framework violation: business logic in Rails controllers → move to service objects
3) Mass assignment vulnerability: missing strong parameters in controller actions
4) Performance issue: N+1 database queries → use includes/preload for eager loading
5) Test isolation violation: shared state between specs or missing test data cleanup

Warnings (non-blocking):
- Opportunities for query optimization

SLA:
- Resolve blockers within 24h. I’ll recheck and escalate at 48h if still open.
Labels applied: qa:changes-required
```

24h reminder (T+24h):
```markdown
Reminder: Blockers still open. Please address within the next 24h.
Labels updated: qa:stalled (in addition to qa:changes-required)
```

48h escalation (T+48h):
```markdown
Escalating due to unresolved QA blockers after 48h.
@<author> @<squad_lead> Please prioritize.
Labels updated: qa:escalate (in addition to qa:changes-required)
```

Approval (after fixes):
```markdown
All QA blockers resolved. QA-Approved: true
Labels updated: qa:approved
```

### CODEOWNERS and branch rules
- Add QA team as CODEOWNERS for `spec/`, `pages/`, `locators/`, `api/`, `test-data/` to require QA review
- Branch protection: require at least 1 approving review from CODEOWNERS (no CI checks required)


### Optional Kanban flow (label-driven)
- Columns: Review pending → Changes required → Stalled (24h) → Escalate (48h) → Approved
- Move cards by labels only; no tooling required

### Optional GitHub label setup (one-time)
```bash
gh label create "qa:review-pending"    --color BFDADC --description "QA review not started"
gh label create "qa:changes-required"  --color D73A4A --description "Blockers found"
gh label create "qa:warn"              --color F9D0C4 --description "Non-blocking issues"
gh label create "qa:stalled"           --color FBCA04 --description "No response after 24h"
gh label create "qa:escalate"          --color B60205 --description "No resolution after 48h"
gh label create "qa:approved"          --color 0E8A16 --description "QA sign-off"
```

### Incremental implementation roadmap
- Phase 1 (immediate):
  - Create labels; update PR template with QA Compliance Checklist
  - Add CODEOWNERS for QA; adopt saved replies; begin manual label-based SLA
- Phase 2 (short-term):
  - Copilot posts structured review comments using existing guideline checks
  - Copilot applies/removes labels based on review state
- Phase 3 (mid-term):
  - Add optional pre-commit hints (regex-based) for common smells (sleep, absolute XPath, equals on class/text)
- Phase 4 (future):
  - Lightweight dashboard (labels-based) to visualize PR QA states; refine SLAs and exceptions policy
