# CI/CD

> Generated: 2026-11-28  
> Commit: prettier on openapi.yaml (`08ddd58`)  
> Keyword: cicd

## Overview

GitHub Actions validates every PR to `main`, then deploys a delta package on merge. Auth to the org uses JWT with secrets (`SF_CLIENT_ID`, `SF_USERNAME`, `SF_INSTANCE_URL`, `SF_JWT_KEY`) and an External Client App / Connected App style integration user.

## Pipeline diagram

![CI/CD pipeline](images/cicd-pipeline.png)

### Node Descriptions

| Node ID    | Label               | Description                                                                                              |
| ---------- | ------------------- | -------------------------------------------------------------------------------------------------------- |
| `Setup`    | installDependencies | Reusable workflow: `npm ci`, detects `has_js` / `has_tests` / `has_metadata`, warms SF CLI plugin cache. |
| `Lint`     | lint                | Prettier, ESLint (if JS), Salesforce Code Analyzer (sev1/sev2 fail), gitleaks.                           |
| `Test`     | test                | LWC Jest with coverage when tests exist.                                                                 |
| `Validate` | deploy-validate     | JWT auth, sfdx-git-delta package for the PR, `sf project deploy validate` with RunLocalTests.            |
| `Pre`      | pre-deploy          | Runs `scripts/apex/pre` (e.g. abort prior draft-expiry jobs).                                            |
| `Deploy`   | deploy              | Delta deploy to the org on push to `main` (`force-app/**`).                                              |
| `Post`     | post-deploy         | Runs `scripts/apex/post` (schedule draft expiry, assign Booking API access to Automated Process).        |

## Workflow files

| File                                 | Trigger              | Role                                           |
| ------------------------------------ | -------------------- | ---------------------------------------------- |
| `.github/workflows/ci.yml`           | PR → main            | Orchestrates setup → lint ∥ test → validate    |
| `installDependencies.yml`            | `workflow_call`      | Shared setup + source detection outputs        |
| `lint.yml`                           | `workflow_call`      | Quality gates                                  |
| `test.yml`                           | `workflow_call`      | Jest                                           |
| `deploy-validate.yml`                | `workflow_call`      | Check-only deploy                              |
| `deploy.yml`                         | push main / dispatch | Real deploy; concurrency group `deploy-to-org` |
| `pre-deploy.yml` / `post-deploy.yml` | called from deploy   | Apex script hooks                              |

## Local scripts

```
scripts/apex/
├── addTestData.apex          # Seed mock org for REST/Postman demos
├── assignSkyBridgeGuestBooking.apex
├── pre/abortDraftExpiry.apex
└── post/
    ├── scheduleDraftExpiry.apex
    └── assignBookingApiAccessToAutomatedProcess.apex
```

`addTestData.apex` creates ≥5 parents with ≥10 children each (countries→airports, airlines→aircraft, flights→crew, bookings→tickets) so OpenAPI/Postman exercises have local `flightId`s.

## Related files

| File                                              | Purpose                            |
| ------------------------------------------------- | ---------------------------------- |
| `_AgentDocs/ExternalClientApp-GitHubActionsCI.md` | CI External Client App setup notes |
| `_AgentDocs/ExternalClientApp-Postman_Tests.md`   | Postman OAuth app notes            |
| `manifest/`                                       | Package manifests when needed      |

## Notes

- Validate falls back to a full package validation if delta generation fails.
- Deploy concurrency is serialized (`cancel-in-progress: false`) so merges do not race the org.
- PR CI concurrency cancels superseded runs on the same branch.
