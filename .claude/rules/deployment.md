# Deployment

<!-- Rule file for {{PROJECT_NAME}} -->
<!-- This file is referenced from CLAUDE.md using @-syntax -->

## Overview

Deployments run through the devops agent. `.claude/hooks/deploy-guard.sh` is an opt-in tripwire: it blocks matching commands outside the devops agent once you add patterns to `.claude/hooks/deploy-patterns.local` (none are active by default). Walkthrough: `docs/guides/NATIVE_ENFORCEMENT.md`.

---

## DevOps Agent Policy

Deploy only through the devops agent, and only after the verification below (hook pointer: Overview).

### Why This Matters:
- Prevents deploying to wrong environment (e.g., production instead of staging)
- Ensures environment-specific configurations are correct
- Validates infrastructure state before deployment
- Documents deployment verification in agent logs

---

## Verification Requirements

Before deploying:
1. **Invoke devops agent** (the hook in Overview is a tripwire, not a guarantee)
2. **DevOps reads**: `docs/architecture/04_deployment_environments/{env}.md`
3. **DevOps reads**: `docs/devops/{01_Local|02_Staging|03_Production}/README.md`
4. **DevOps outputs** verification summary
5. **Only then** proceed with deployment

### Verification Checklist:
- Target environment matches intended deployment
- Environment variables are configured correctly
- Infrastructure dependencies are available
- Database migrations are compatible
- Rollback plan is documented
