# Learnable System Design — Technical Reference

Start with the [plain-language system overview](SYSTEM_DESIGN.md). This reference preserves the detailed proposed implementation baseline.

**Status:** Draft implementation baseline for review  
**Version:** 0.1  
**Date:** 26 November 2026  
**Scope:** Public website, learner application, platform backend, and engineering execution infrastructure

Learnable is a cross-platform engineering learning platform. A learner discovers a course, studies its lessons, creates a project, runs a lab, receives an assessment, and builds a portfolio. Web and mobile share the learner’s identity, durable project data, and progress. Engineering workloads run in isolated backend environments.

This document defines the proposed system to build. The repository currently runs a frontend-only Flutter adventure preview: welcome/profile flow, world map, a 17-subject Library with introductory lessons and exercises, Quest Journal, project/run previews, local robot kinematics, a built-in circuit lab, and data plots. Browser previews use local storage; native and guest previews retain session state. Initial API/authentication scaffolding is disconnected from the default frontend. The backend contracts below remain integration targets. The companion [architecture review](learnable-architecture-review.md) explains the principal tradeoffs.

## 1 Goals and first release

### 1.1 Product goals

- Provide structured learning that leads to working engineering projects.
- Support continuity between desktop browsers, Android, and iOS.
- Evaluate project outcomes using reproducible, server-controlled assessments.
- Reward verified completion through XP, quests, and achievements.
- Add languages and simulation engines through versioned adapters.
- Keep course browsing and account operations responsive when engineering capacity is saturated.

### 1.2 Expanded product scope and pilot

The [confirmed course/lab scope](SYSTEM_DESIGN.md#confirmed-course-and-lab-requirements) supersedes the original one-course product boundary. All 17 subjects have local starter lessons and practice workspaces. The user requires a built-in Learnable electronics simulator, learner-selected robot hardware, lesson-linked exercises, and relevant data plots. The existing motor-control execution architecture remains a first production adapter, not the only supported lab design.

Current local adapters are native Flutter robot kinematics, a bounded DC nodal circuit solver with a GPIO teaching-language runner, an analytical RC experiment, and CSV plotting. Each must identify its actual source of measurements. The circuit runner executes only its documented `SET`/`WAIT` language and must not claim C++ or MCU execution. Robot task/sensor selection must not claim implementation of localization, mapping, SLAM, LIO, or VIO. Runtime contracts for real robot controllers, two-machine ROS 2, programming/rendering, Flutter compilation, MCU emulation, and computer sessions remain to be designed and integrated with isolated execution. No frontend-provided result or self-review is an authoritative grade.

The first release supports individual learners, first-party courses, one C++ motor-control lab, project snapshots, automated assessment, basic XP, and optional portfolio publication. It includes minimal instructor publishing and operator support screens.

Team workspaces, institutional tenancy, a course marketplace, payments, and social feeds are later capabilities. Interactive machine sessions, broader code execution/rendering, and MCU emulation are confirmed lab requirements awaiting runtime implementation; do not remove them from product scope merely because the initial production adapter is narrower.

The core acceptance journey is:

1. Browse a published course without signing in.
2. Sign in and enroll in a specific course version.
3. Create a private project from that course’s template.
4. Edit on desktop, save, and run a versioned motor lab.
5. Submit an immutable source snapshot for authoritative assessment.
6. Receive feedback, course progress, and one eligible XP reward.
7. Inspect the result from another device.
8. Deliberately publish a selected project version to a public portfolio.

## 2 Architecture decisions

| Concern | Proposed baseline | Reason |
| --- | --- | --- |
| Public website | Astro with HTML rendering | Public content needs indexable documents and ordinary browser navigation |
| Authenticated product | Flutter for web, Android, and iOS | Shared learning logic and adaptive interfaces |
| Flutter state and navigation | Riverpod and go_router | Centralized dependencies, feature state, and guarded routes |
| Client API access | Dio and generated typed models | Explicit request, error, and serialization contracts |
| Main backend | FastAPI modular monolith | One application deployment with clear domain ownership |
| Database | PostgreSQL, SQLAlchemy, Alembic | Transactions, constraints, and controlled schema changes |
| Background processing | Celery with a dedicated Redis broker | Short orchestration, notification, and event-processing tasks |
| Cache and transient streams | Separate Redis instance from the broker | Cache eviction must not interfere with task delivery |
| Durable files | S3-compatible object storage | Source snapshots, binaries, telemetry archives, and published artifacts |
| Desktop editor | Monaco behind a web-specific bridge | Editor integration isolated from shared Flutter features |
| Execution boundary | Dedicated Linux hosts with a validated sandbox runtime | Submitted code does not share application privileges |
| Initial sandbox candidate | gVisor, subject to compiler and workload validation | Additional isolation beyond ordinary container configuration |
| Identity | Standards-based OIDC provider | Delegate credential authentication and recovery |
| Initial deployment | Docker Compose on separate application and execution infrastructure | Limited operational scope without requiring a cluster scheduler |

Flutter documents the limitations of its web output for content-heavy, search-oriented websites. Astro supports both prerendered pages and selected routes rendered on demand. Public and application frontends therefore share content and visual tokens, rather than a rendering implementation. [Flutter Web FAQ](https://docs.flutter.dev/platform-integration/web/faq), [Astro rendering](https://docs.astro.build/en/guides/on-demand-rendering/).

The identity provider, hosting vendor, object storage vendor, and final sandbox are deployment decisions. They must satisfy the contracts in this document; no vendor account or deployment is assumed to exist.

## 3 System context and trust boundaries

```mermaid
flowchart TB
    Visitor[Public visitor] --> Public[Public website]
    Learner[Learner on web or mobile] --> App[Flutter application]
    Staff[Instructor or operator] --> Portals[Protected portal routes]
    Public --> Edge[HTTPS ingress]
    App --> Edge
    Portals --> Edge
    Edge --> API[FastAPI application]
    API --> Identity[OIDC provider]
    API --> DB[(PostgreSQL)]
    API --> Storage[(Object storage)]
    API --> Cache[(Cache and transient streams)]
    DB --> Relay[Outbox relay]
    Relay --> Queue[(Task broker)]
    Queue --> Worker[Application worker]
    Worker --> API
    Worker --> Control[Execution control service]
    Control --> Sandbox[Disposable learner sandbox]
    Control --> Grader[Trusted assessment orchestrator]
    Control --> Storage
    Control --> API
    Grader --> API
```

The diagram shows logical components. Application workers share the monolith’s module interfaces and can access its database through those modules; they do not need public HTTP round trips for local operations.

| Boundary | Allowed responsibilities | Prohibited access |
| --- | --- | --- |
| Public and learner clients | Submit authorized requests and display results | Direct database, broker, runtime, or grading authority |
| Application services | Own accounts, permissions, courses, jobs, grades, and progress | Run learner code in API or application-worker processes |
| Execution control service | Provision allowlisted sandboxes, enforce limits, collect outputs | Broad application database credentials or arbitrary client-selected host configuration |
| Learner sandbox | Compile and run a specific submitted snapshot | Application network, Docker socket, host mounts, infrastructure credentials, hidden grader configuration |
| Assessment orchestrator | Run fixed tests and validate metrics for an authorized submission | Treat learner stdout as an authoritative grade |

The trusted orchestrator communicates with learner code across a bounded protocol. It never imports or executes submitted code in its own process. Any evaluator step that executes learner binaries uses the same sandbox policy.

## 4 Experiences and routing

Use one product origin for public pages, `/app/*`, `/teach/*`, `/admin/*`, `/api/*`, and `/ws/*` initially. An ingress routes these paths to the appropriate deployment. User-controlled HTML and other active artifacts use a separate origin without application cookies. Service status runs independently of the main application.

| Experience | Routes | Access |
| --- | --- | --- |
| Public discovery | `/`, `/about`, `/explore`, `/courses`, `/courses/{slug}`, `/labs`, `/labs/{slug}`, `/projects`, `/projects/{slug}` | Published information only |
| Public information | `/community`, `/pricing`, `/instructors`, `/contact`, `/faq`, `/help` | Anonymous; publish pages when their services exist |
| Policies | `/privacy`, `/terms`, `/cookies`, `/guidelines` | Anonymous; content reflects actual product behavior |
| Service status | `/status` | Redirect to independently hosted status page |
| Learner | `/app/dashboard`, `/app/learning`, `/app/projects`, `/app/progress`, `/app/profile`, `/app/settings` | Active authenticated account |
| Workspace | `/app/projects/{id}/workspace` | Project membership and any required lab entitlement |
| Instructor | `/teach/courses`, `/teach/courses/{id}`, `/teach/submissions` | Assigned course capability |
| Operator | `/admin/users`, `/admin/content`, `/admin/jobs`, `/admin/audit` | Explicit operator capability and elevated authentication |

The later Library, Quests, Challenges, Repositories, Labs, Character, Certificates, and Community screens fit beneath these experiences. They need not all be top-level navigation items.

Public catalogs query a published-content projection. Marketing pages can be static; catalog and portfolio pages render current publication state with bounded caching. Unpublishing invalidates caches. Responses containing personalized data are private and are never stored in a shared CDN cache.

The Contact form posts to the API. The API validates and persists the inquiry before returning a reference number. Delivery to the configured support destination is asynchronous and retryable; the UI confirms receipt, not successful email delivery. Apply rate limits, payload limits, and abuse detection.

## 5 Frontend design

Keep the existing Flutter project at the repository root initially. Tablet is an adaptive layout, not a separate application target.

**Approved visual and interaction contract:** use the Aether Archipelago adventure theme across the map, courses, lessons, projects, engineering workspace, progress, portfolio, account screens, and staff tools. [Overview section 9](SYSTEM_DESIGN.md#9-one-adventure-theme-for-the-whole-product) maps places to capabilities, defines responsive and accessibility behavior, and distinguishes prototype practice from authoritative results. [The adventure concept](design/learnable-adventure.html) is the visual reference; its demonstration interactions are not evidence of implemented backend capabilities.

Use `lib/design_system/adventure_theme.dart` for shared Flutter colors, typography, panels, and controls. Carry these tokens into the future public website. The map is an entry point into normal, labeled application workflows: Library for learning, Workshop for projects/labs, Observatory/Quest Journal for progress, and Portfolio Beacon for explicit publication. Keep the route and permission contracts in section 4. Do not invent in-world substitutes for technical actions such as Save, Run, Submit, Cancel, and Publish.

The current `LearningJourney` uses `PreviewLearningApi` by default. Browser preview progress survives reloads on the same origin, while native previews retain it in memory. Neither profile names nor locally stored progress provide authentication or assessment evidence. Production enrollment, grades, XP, and publication must be derived from authorized backend records. A locally answered checkpoint and fan animation cannot satisfy assessment or reward contracts.

```text
learnable/
  lib/
    app/                    # Bootstrap, routes, themes, session state
    core/                   # API client, errors, storage, realtime
    design_system/          # Shared visual tokens and widgets
    features/
      identity/
      dashboard/
      learning/
      projects/
      workspace/
      progression/
      profile/
      instructor/
      admin/
  public_site/              # Astro public website
  backend/                  # FastAPI modules and application workers
  engineering/              # Execution controller, engine adapters, images
  contracts/                # OpenAPI and event schemas
  infrastructure/           # Compose, deployment and monitoring configuration
  test/
  SYSTEM_DESIGN.md
```

Features contain presentation, domain, and data layers when the behavior warrants those boundaries. Domain code has no widget or HTTP-client dependency. Extract independent Dart packages only when multiple consumers or enforceable ownership justify them.

| Capability | Desktop web | Mobile and tablet |
| --- | --- | --- |
| Courses, progress, profile | Full | Full with adaptive layout |
| Project files and results | Full | Browse, download, and lightweight editing |
| Editing | Monaco, file tabs, keyboard commands | Lightweight editor; tablet enhancement depends on tested capabilities |
| Lab execution | Submit, cancel, inspect output | Submit, cancel, monitor |
| Simulation | Detailed plots and controls | Simplified plots and controls |
| Terminal and debugger | Later feature | Deferred |

Monaco does not support mobile browsers or mobile web frameworks. Select the editing experience using tested platform capabilities as well as viewport size. [Monaco FAQ](https://github.com/microsoft/monaco-editor#faq).

Autosave writes a draft revision using optimistic concurrency. A stale revision returns `409` and preserves the local draft for reconciliation. “Run” first creates an immutable source snapshot; it does not execute a changing workspace directory. Mobile caches lesson content, notes, and recent results. Grading, authoritative completion, XP, and execution remain online operations. Offline lesson progress is submitted as a retry-safe intent and validated against the enrollment version.

## 6 Backend modules and ownership

```text
backend/app/
  main.py
  core/                     # Configuration, database, auth verification, errors
  modules/
    identity/
    learning/
    projects/
    engineering/
    assessment/
    progression/
    publication/
    notifications/
    operations/
  api/v1/
  workers/
```

| Module | Owns | Exposes to other modules |
| --- | --- | --- |
| Identity | User identity links, profiles, account state, roles, sessions | Principal and capability checks |
| Learning | Courses, versions, lessons, enrollments, lesson progress | Published content and completion requirements |
| Projects | Ownership, membership, files, revisions, source snapshots, repository links | Authorized immutable snapshots |
| Engineering | Lab definitions, environments, sessions, jobs, attempts, quotas, artifacts | Run lifecycle and validated artifact metadata |
| Assessment | Assessment versions, submissions, evaluations, grade revisions | Authoritative completion evidence |
| Progression | Completion records, XP ledger, reward rules, quest state | Progress summaries and reward events |
| Publication | Portfolio entries and published project versions | Public projections and publication lifecycle |
| Notifications | Delivery preferences, delivery attempts, contact inquiries | Delivery scheduling and user notifications |
| Operations | Audit records, moderation and operational controls | Authorized support actions and diagnostics |

Each module owns writes to its tables. Cross-module behavior uses explicit application services or events; route handlers do not manipulate another module’s tables directly. Transactions may span module services within the monolith when an invariant requires atomicity. Separate processes do not imply separate databases.

Repositories, simulation adapters, quests, credentials, commerce, and community can grow into dedicated modules as their workflows arrive. Billing later grants access through an Entitlement interface; learning code does not depend on payment-provider responses.

## 7 Data model

Use UUID identifiers, UTC timestamps, explicit foreign keys, and version columns for mutable aggregates. JSONB holds versioned engine configuration and rubric payloads; identity, ownership, state, and core relationships remain relational. Index owner and status filters, enrollment lookup, queued jobs, due outbox events, and publication slugs.

| Entity | Essential fields | Constraints and relationships |
| --- | --- | --- |
| User | id, state, display_name, created_at | State gates all protected operations |
| IdentityLink | user_id, issuer, subject | Unique `(issuer, subject)`; account linking requires verification |
| RoleAssignment | user_id, capability, scope_type, scope_id | Global and resource-scoped grants distinguished |
| Course | id, slug, owner_id, published_version_id | Slug unique; published pointer references an immutable version |
| CourseVersion | id, course_id, version, state, manifest | Unique course/version; published content immutable |
| LessonVersion | id, course_version_id, position, content_ref | Ordered within the course version |
| Enrollment | id, user_id, course_version_id, state | Unique user/course-version for the pilot |
| LessonProgress | enrollment_id, lesson_version_id, state | Unique enrollment/lesson; server validates transition |
| Project | id, owner_id, course_version_id, draft_revision | Private by default; course linkage optional |
| ProjectMember | project_id, user_id, permission | Unique project/user; owner initially the only member |
| SourceSnapshot | id, project_id, content_hash, object_key, manifest | Immutable; authorization comes from its project |
| EnvironmentVersion | id, image_digest, toolchain_manifest, policy_id, state | No mutable image tags as execution identity |
| LabVersion | id, lab_id, version, engine, config, environment_version_id | Immutable configuration and capability declaration |
| WorkspaceSession | id, project_id, user_id, state, expires_at | Session does not own the only durable file copy |
| ExecutionJob | id, owner_id, snapshot_id, lab_version_id, state, active_attempt_id | Immutable execution input; guarded state transitions |
| ExecutionAttempt | id, job_id, number, lease_token, lease_expires_at, runtime_id | Unique job/attempt-number; late attempts cannot finalize a job |
| Artifact | id, job_id, attempt_id, object_key, digest, size, media_type, visibility | Objects private until authorized publication |
| AssessmentVersion | id, lab_version_id, rubric, grader_digest | Immutable evaluator rules |
| Submission | id, enrollment_id, assessment_version_id, snapshot_id, state | Exact input and assessment version retained |
| Evaluation | id, submission_id, attempt_id, metrics, verdict, evidence_refs | Append-only result history |
| GradeRevision | id, submission_id, evaluation_id, revision, supersedes_id | One authoritative current revision selected transactionally |
| Completion | id, user_id, activity_version_id, evidence_id, state | Unique qualifying completion per user/activity-version |
| XPTransaction | id, user_id, completion_id, rule_version_id, delta, reverses_id | Unique original reward eligibility; corrections reference earlier entries |
| PortfolioEntry | id, owner_id, snapshot_id, selected_artifacts, slug, state | Explicit publication; no automatic draft exposure |
| OutboxEvent | id, aggregate_id, aggregate_version, type, payload, published_at | Written with the corresponding business transaction |
| ConsumerReceipt | consumer, event_id, processed_at | Unique consumer/event; committed with its business effects |
| IdempotencyRecord | principal_id, operation, key, request_hash, resource_id | Unique principal/operation/key |
| QuotaReservation | id, user_id, job_id, budget_period, reserved, consumed, state | Reservation and job admission are atomic |

```mermaid
erDiagram
    USER ||--o{ ENROLLMENT : has
    COURSE ||--o{ COURSE_VERSION : versions
    COURSE_VERSION ||--o{ ENROLLMENT : receives
    COURSE_VERSION ||--o{ LESSON_VERSION : contains
    USER ||--o{ PROJECT : owns
    PROJECT ||--o{ SOURCE_SNAPSHOT : captures
    SOURCE_SNAPSHOT ||--o{ EXECUTION_JOB : runs
    LAB_VERSION ||--o{ EXECUTION_JOB : configures
    EXECUTION_JOB ||--o{ EXECUTION_ATTEMPT : attempts
    EXECUTION_ATTEMPT ||--o{ ARTIFACT : produces
    ENROLLMENT ||--o{ SUBMISSION : submits
    SOURCE_SNAPSHOT ||--o{ SUBMISSION : supplies
    ASSESSMENT_VERSION ||--o{ SUBMISSION : evaluates
    SUBMISSION ||--o{ EVALUATION : records
    EVALUATION ||--o{ GRADE_REVISION : supports
    USER ||--o{ COMPLETION : earns
    COMPLETION ||--o{ XP_TRANSACTION : rewards
    SOURCE_SNAPSHOT ||--o{ PORTFOLIO_ENTRY : publishes
```

The ER diagram summarizes relationships; the entity table defines the constraints. Published content follows `draft → published → retired`. Editing published content creates a new version. Existing enrollments stay pinned until an explicit migration maps their progress and assessment requirements. Environment retirement can disable new executions while preserving results and provenance.

Store large source archives, compiled artifacts, and telemetry in object storage. A snapshot manifest includes paths, sizes, and hashes. Validate archive paths, symlinks, entry counts, compressed and expanded sizes before sandbox mounting. Object upload and database commit are not atomic: stage objects, verify them, commit references, and garbage-collect abandoned uploads after a grace period.

## 8 Authentication and authorization

Use OIDC Authorization Code flow with PKCE and exact registered redirect URIs. Bind login state to the initiating client and validate issuer, audience, expiry, and nonce as applicable. Public clients must use PKCE under OAuth security best practice. [RFC 9700](https://www.rfc-editor.org/rfc/rfc9700.html).

- **Browser:** FastAPI completes the provider callback and establishes an opaque server session in a Secure, HttpOnly, host-only cookie. Use SameSite protection plus CSRF tokens and origin checks for unsafe requests. Provider refresh credentials remain server-side.
- **Native:** Use the system browser and PKCE. Store refresh credentials in platform-secure storage and send short-lived API access credentials in the Authorization header. Tie API access to a revocable device session; logout revokes the session and refresh capability. Exact token exchange and introspection depend on the selected provider.
- **All clients:** Resolve a Learnable user from verified identity. Check account state, resource permissions, and entitlements on the backend. Route guards improve navigation but grant no authority.

| Operation | Required authorization |
| --- | --- |
| Read public course | Course version published |
| Read lesson | Enrollment or explicit preview permission |
| Save project | Owner or project write permission |
| Launch lab | Project access, lab access, active account, available quota |
| Download private artifact | Access to originating project or submission |
| Edit course | Course ownership or scoped author capability |
| Publish course | Scoped publishing capability |
| Change grade | Scoped grading capability, recorded reason, audit entry |
| Cancel another user’s job | Operator execution capability, recorded reason |
| Publish portfolio entry | Project owner and approved artifact selection |

Require MFA or equivalent step-up authentication for operator capabilities. Audit privilege changes, publication, grade corrections, account actions, and operator job actions. Job IDs and object keys are identifiers, never access grants.

## 9 API contracts

REST APIs use `/api/v1`, JSON, UTC timestamps, cursor pagination, and consistent machine-readable errors. Publish OpenAPI contracts and generate or validate Dart models against them. Breaking wire changes require a new API version or an explicit compatibility window for deployed mobile clients.

| Method and path | Purpose | Successful result |
| --- | --- | --- |
| `GET /catalog/courses` | Published catalog with filters | `200` paginated courses |
| `GET /catalog/courses/{slug}` | Public course details | `200` published projection |
| `GET /me` | Identity, capabilities, account state | `200` principal summary |
| `POST /enrollments` | Enroll in a course version | `201` enrollment |
| `PUT /enrollments/{id}/lessons/{lesson_id}/progress` | Record validated lesson progress | `200` progress |
| `POST /projects` | Create private project from template | `201` project |
| `PUT /projects/{id}/files/{path}` | Save file with expected draft revision | `200` new revision |
| `POST /projects/{id}/snapshots` | Freeze source and manifest | `201` snapshot |
| `POST /workspaces` | Open authorized project session | `201` session |
| `POST /executions` | Queue a practice run | `202` durable job reference |
| `GET /executions/{id}` | Read authoritative job state | `200` job and artifact references |
| `POST /executions/{id}/cancel` | Request termination | `202` pending cancellation or `200` terminal state |
| `POST /submissions` | Queue authoritative grading | `202` submission and grading job |
| `GET /submissions/{id}` | Read feedback and grade revision | `200` submission result |
| `GET /progression/me` | Read XP and completion summary | `200` progress projection |
| `POST /portfolio-entries` | Publish selected source and artifacts | `201` published entry |
| `DELETE /portfolio-entries/{id}` | Unpublish an entry | `204` |
| `POST /contact-inquiries` | Persist a public contact inquiry | `202` reference number |

These paths are relative to `/api/v1`. Instructor and operator endpoints use `/instructor/*` and `/admin/*` with the same authorization service. Engine-control endpoints are private service interfaces, never part of the public API.

### 9.1 Execution request

```http
POST /api/v1/executions
Idempotency-Key: 016aed01-47cc-4885-8c85-7c69d792e115
Content-Type: application/json

{
  "project_id": "5b5cb930-f976-45f7-a1d4-dc72ce556611",
  "snapshot_id": "403a3901-6c7c-410f-b0eb-280e68fe6623",
  "lab_version_id": "014e3c93-088c-42b5-b4db-103c9ae3a802",
  "parameters": {"target_velocity_rad_s": 15.0}
}
```

```json
{
  "id": "f950fbb2-e66f-43ad-b95a-a054fa6cf32d",
  "state": "queued",
  "status_url": "/api/v1/executions/f950fbb2-e66f-43ad-b95a-a054fa6cf32d",
  "stream_id": "execution:f950fbb2-e66f-43ad-b95a-a054fa6cf32d"
}
```

The server resolves the environment, resource policy, and allowed parameters from the lab version. Clients cannot submit an image name, host mount, shell command, grader path, or resource-limit override.

Require idempotency keys for job creation, submission, and publication. Scope keys by principal and operation, store a canonical request hash, and return the original resource for an identical retry. Reusing a key with a different body returns `409`. Retain keys for at least the supported client retry window; proposed pilot retention is seven days. Permanent business constraints still prevent duplicate rewards after that window.

### 9.2 Submission request

`POST /submissions` accepts `enrollment_id`, `assessment_version_id`, and `snapshot_id`. It validates their compatibility and creates a new grading job with fixed assessment parameters. A successful practice run is useful feedback but does not become a grade merely because the client supplies its job ID.

### 9.3 Errors and concurrency

```json
{
  "error": {
    "code": "project_revision_conflict",
    "message": "The project changed on another device.",
    "request_id": "req_8c1f04",
    "details": {"expected_revision": 12, "current_revision": 13}
  }
}
```

Use `401` for missing or expired authentication, `403` for denied capabilities, `404` for unavailable resources where existence should not be disclosed, `409` for state/version conflicts, `422` for invalid input, `429` for quota or admission limits, and `503` for temporary dependency failure. Include `Retry-After` where meaningful. Resource updates carry an expected version or `If-Match`; the database update checks it atomically.

## 10 Workspace and execution lifecycle

### 10.1 Durable sessions

The pilot workspace is an editor and run monitor, not an always-running development container. Files are durable project data; each run receives a disposable sandbox. A workspace session follows `active → expired | closed`. Reopening creates a session against the same project and saved revision.

Disconnecting a client does not immediately cancel an admitted job. The job continues within its hard deadline. A later client can observe it after authentication. Future persistent IDE sessions require a separate idle timeout, volume lifecycle, and resource reservation policy.

### 10.2 Job state machine

```mermaid
stateDiagram-v2
    [*] --> queued
    queued --> provisioning: attempt claimed
    provisioning --> running: sandbox ready
    running --> succeeded: validated completion
    running --> failed: compile or runtime failure
    provisioning --> failed: attempts exhausted
    running --> timed_out: deadline exceeded
    provisioning --> queued: retryable infrastructure failure
    running --> queued: retryable infrastructure failure
    queued --> cancelled: cancel before claim
    provisioning --> cancel_requested: cancellation accepted
    running --> cancel_requested: cancellation accepted
    cancel_requested --> cancelled: termination confirmed
    succeeded --> [*]
    failed --> [*]
    timed_out --> [*]
    cancelled --> [*]
```

Every retry creates a new ExecutionAttempt. Record `failure_kind`, diagnostic code, timestamps, and resource usage on the attempt. A rejected admission request creates no runnable job. Queue expiry produces a terminal failure with `queue_deadline_exceeded` so jobs cannot wait indefinitely.

### 10.3 Admission and dispatch

1. Authenticate and authorize the snapshot and lab.
2. Validate input parameters and environment availability.
3. In one database transaction, reserve user quota, create the job, save idempotency metadata, and insert an outbox event.
4. Return `202` after commit.
5. The relay publishes the event. A dispatcher atomically claims eligible work and issues an attempt-scoped execution grant to the controller.
6. The controller validates the grant, fetches the immutable snapshot, provisions the sandbox, and reports attempt state.
7. The controller uploads bounded outputs and artifact manifests, then calls the private completion interface.
8. The application accepts completion only for the active attempt and expected job state, finalizes quota, and emits durable events.

A dispatch grant identifies the job, attempt, image digest, snapshot digest, policy, allowed artifact prefix, and deadline. Service authentication uses mutually authenticated TLS or an equivalent short-lived workload identity. The sandbox receives none of the controller’s credentials.

### 10.4 Leases and recovery

The application database is authoritative for leases. Proposed starting values are a 10-second heartbeat and 45-second lease. Controllers enforce the hard deadline locally and stop a sandbox when its lease cannot be renewed. A reconciler runs every 15 seconds to identify expired attempts, cancellation requests, and queued work without dispatch progress.

Use a fencing token for each attempt: stale attempts may upload only to their own temporary artifact prefix and cannot overwrite accepted results. Before launching a replacement, confirm termination of the prior runtime or isolate its host and wait beyond its locally enforced lease. This prevents retries from silently multiplying active compute.

Retry infrastructure failures at most twice in the pilot. Do not automatically retry deterministic compilation failures, failed assessment criteria, or user timeouts. If cancellation wins the database race against completion, reject later completion; if completion wins, cancellation returns the terminal state. A job is not marked cancelled until termination is confirmed or the host is fenced and its runtime deadline has passed.

Celery handles short dispatch and processing tasks; a multi-minute simulation is not held open as the authoritative Celery task lifecycle. Redis transport can redeliver tasks around visibility timeouts. Duplicate dispatch must therefore be harmless, and database reconciliation must recover even if broker data is lost. [Celery Redis caveats](https://docs.celeryq.dev/en/main/getting-started/backends-and-brokers/redis.html).

## 11 Engineering sandbox and simulation contract

### 11.1 Sandbox policy

- Dedicated execution hosts have no application database or identity-provider credentials.
- Run each learner workload in its own sandbox with an allowlisted image digest.
- Deny network access by default, including metadata services and private application networks.
- Provide read-only toolchain files and source inputs plus a bounded writable scratch area.
- Deny privileged mode, host devices, host PID/network namespaces, Docker sockets, and arbitrary mounts.
- Enforce CPU, memory, process-count, storage, output, and wall-clock limits independently of the learner process.
- Compile within the sandbox too; build scripts and compiler inputs are untrusted.
- Collect outputs through a validating controller and delete the runtime after completion.

Ordinary container provisioning must not be exposed as a general learner API. Docker documents how daemon control and mount configuration can affect the host. gVisor is a candidate isolation boundary, but the selected compiler and workload must pass compatibility and security tests before launch. [Docker security](https://docs.docker.com/engine/security/), [gVisor architecture](https://gvisor.dev/docs/architecture_guide/intro/).

### 11.2 Engine adapter

The execution control service calls an adapter interface. Keep provider-specific processes and arguments behind the adapter.

```python
class SimulationEngine:
    def capabilities(self) -> EngineCapabilities: ...
    async def create(self, manifest: RunManifest) -> EngineHandle: ...
    async def start(self, handle: EngineHandle) -> None: ...
    async def status(self, handle: EngineHandle) -> EngineStatus: ...
    async def command(self, handle: EngineHandle, command: EngineCommand) -> CommandResult: ...
    def telemetry(self, handle: EngineHandle) -> AsyncIterator[TelemetryFrame]: ...
    async def artifacts(self, handle: EngineHandle) -> list[ArtifactManifest]: ...
    async def terminate(self, handle: EngineHandle) -> None: ...
```

Capabilities declare support for pause, resume, reset, checkpoint, step, deterministic execution, and interactive controls. Unsupported commands return a typed error. Commands have identifiers, expected state versions, and bounded inputs. Reset creates a new run epoch so earlier telemetry cannot be mixed with the reset state.

Future Renode, QEMU, ngspice, or robotics adapters require their own validated platform and peripheral support matrix. They are not interchangeable implementations of identical timing semantics.

### 11.3 First lab

The DC motor lab accepts a C++ controller implementing a fixed `step(observation, dt)` contract and returning a bounded motor command. The trusted harness owns the plant state, simulated clock, input scenarios, and output validation. Learner code executes in a sandbox and exchanges bounded numeric messages with that harness.

Use a versioned plant model with documented inertia, damping, electrical parameters, actuator limits, timestep, and numerical integration method. Evaluate overshoot, settling behavior, steady-state error, tracking error, and actuator bounds. Thresholds and weights belong to AssessmentVersion. Repeatability uses fixed scenarios and seeds with numerical tolerances; binary-identical output across different architectures is not assumed.

An illustrative public telemetry frame is:

```json
{
  "schema_version": 1,
  "simulation_time_s": 2.45,
  "target_velocity_rad_s": 15.0,
  "velocity_rad_s": 12.5,
  "position_rad": 28.3,
  "control_fraction": 0.72
}
```

The plant can compute at a much higher rate than the UI updates. Downsample public plots to a proposed maximum of 10 updates per second per run. Preserve full-resolution evidence separately when the rubric requires it. Authoritative grading runs may hide scenario inputs and fine-grained telemetry; practice runs expose helpful debugging output.

## 12 Assessment and progression

```mermaid
sequenceDiagram
    participant L as Learner
    participant A as Application API
    participant D as PostgreSQL
    participant E as Execution controller
    participant G as Assessment orchestrator
    participant P as Progression worker
    L->>A: Submit immutable snapshot
    A->>D: Commit submission, grading job, outbox
    A-->>L: Accepted with submission ID
    A->>E: Dispatch through outbox and worker
    E->>G: Run fixed assessment in isolated environments
    G->>A: Submit authenticated evaluation evidence
    A->>D: Commit grade revision, completion, outbox
    D-->>P: Outbox relay delivers completion event
    P->>D: Commit receipt, eligible XP, progress, outbox
    L->>A: Read submission and progress
    A-->>L: Grade and progression status
```

The API validates attempt identity, submission state, evaluator version, artifact ownership, and rubric output before accepting an evaluation. A learner-controlled return value is evidence for the trusted evaluator to assess, not a verdict to store directly.

Submission lifecycle is `queued → evaluating → graded`, with `failed` and `cancelled` alternatives. Infrastructure failures do not become a failing academic grade. Record assessment failure as a graded result with feedback when execution completed sufficiently to evaluate it.

Completion and reward rules are distinct:

- A trusted grade can establish a qualifying activity completion.
- A reward rule decides whether that completion earns XP.
- Unique eligibility for the pilot is `(user_id, activity_version_id, reward_rule_version_id)`.
- Consumer receipt, reward insertion, and derived balance update commit together.
- Repeated submissions can improve grades without awarding first-completion XP again.
- Regrading appends a GradeRevision. Reward corrections append linked positive or negative transactions; they do not erase history.
- Credential eligibility uses current authoritative completion evidence, not an XP threshold alone.

Store balance and dashboard summaries as rebuildable projections of authoritative records. Expose `progression_status: pending | applied | failed` alongside a newly graded submission so eventual consistency is visible. Reward processing failure does not roll back a valid grade.

The transactional outbox prevents a committed grade from losing its corresponding event at the database-to-broker boundary. Consumers still must tolerate duplicates. [Outbox reliability](https://learn.microsoft.com/en-us/power-platform/architecture/reference-architectures/transactional-outbox-pattern#reliability).

## 13 Events and realtime delivery

### 13.1 Durable domain events

Use versioned event types such as `learning.enrollment.created.v1`, `engineering.job.completed.v1`, `assessment.grade.recorded.v1`, `learning.activity.completed.v1`, `progression.xp.awarded.v1`, and `publication.project.published.v1`.

```json
{
  "event_id": "56f63e98-e2cc-47f0-9566-006aac9bbf5d",
  "type": "assessment.grade.recorded.v1",
  "occurred_at": "2026-11-26T10:00:00Z",
  "aggregate_id": "submission_123",
  "aggregate_version": 3,
  "correlation_id": "submission_123",
  "payload": {
    "user_id": "user_123",
    "grade_revision_id": "grade_456",
    "assessment_version_id": "assessment_v1",
    "passed": true
  }
}
```

Events carry references and necessary facts, not secrets, complete source files, or telemetry arrays. There is no global ordering guarantee. Consumers check aggregate versions where ordering matters, retry transient failures with bounded backoff, and retain exhausted events for operator inspection and replay.

### 13.2 Client streams

WebSocket endpoints are `/ws/workspaces/{session_id}`, `/ws/executions/{job_id}`, and `/ws/notifications`. The gateway authorizes the resource at connection time and each privileged command. Browser origin allowlists, session expiry, message-size limits, and rate limits apply. Native authentication occurs before any protected data is delivered. [OWASP WebSocket security](https://cheatsheetseries.owasp.org/cheatsheets/WebSocket_Security_Cheat_Sheet.html).

```json
{
  "schema_version": 1,
  "event_id": "output_014",
  "type": "execution.output",
  "stream_id": "execution:job_123:attempt_2",
  "sequence": 14,
  "timestamp": "2026-11-26T10:00:00Z",
  "payload": {"stream": "stdout", "data": "Controller started"}
}
```

Sequence numbers are ordered only within a stream. Clients reconnect with the last processed sequence. The gateway replays retained messages or returns `resync_required`; the client then reads a durable job snapshot and starts a new stream epoch. Redis streams can provide bounded replay, but losing them never loses the authoritative job state or grade.

Use bounded buffers. Coalesce or drop telemetry for slow clients, mark gaps, and preserve terminal job transitions through durable API readback. Large logs are paginated artifacts. Apply backoff and jitter to reconnects. Future interactive controls require a single controller lease or equivalent command versioning when multiple devices connect.

## 14 Storage, publication, and retention

Private object prefixes separate source snapshots, execution attempts, assessment evidence, and temporary uploads. All access is mediated by authorization and narrowly scoped, short-lived URLs or a download proxy. An expired URL does not change the underlying ownership policy. Validate content type, size, checksum, and permitted object prefix before accepting an artifact reference.

Publishing creates a PortfolioEntry that points to a selected source snapshot and approved artifacts. It never publishes the live project directory, hidden assessment data, private logs, or embedded credentials automatically. The publishing flow shows the exact selected files and visibility before confirmation. Public code and rich content are escaped or sanitized; active content is served from an isolated origin. Unpublishing removes the public projection and invalidates caches, while private source ownership remains intact.

| Data category | Proposed pilot retention |
| --- | --- |
| Project files and referenced snapshots | Until user deletion or a documented account-retention rule applies |
| Unreferenced staged uploads | 24 hours before garbage collection |
| Practice-run logs and telemetry | 7 days |
| Grading evidence | 90 days, with compact grade provenance retained while the course record exists |
| Realtime replay buffer | 15 minutes or a configured byte limit, whichever is reached first |
| Operational audit events | 180 days with restricted access |
| Backups | 30 days, including deletion through normal backup expiry |

These are product defaults to confirm before launch, not legal retention conclusions. Display relevant retention to learners. Deletion workflows revoke access first, remove live objects and projections, and record pending cleanup; backups expire according to their documented lifecycle. Retaining hashes and versions after artifact expiry preserves provenance but does not guarantee the original run can still be reproduced.

## 15 Deployment and operations

```mermaid
flowchart TB
    Internet[Web and mobile clients] --> CDN[CDN and TLS ingress]
    CDN --> Public[Public website runtime]
    CDN --> Flutter[Flutter static assets]
    CDN --> API[Application API and WebSocket gateway]
    subgraph Application infrastructure
        API --> DB[(PostgreSQL)]
        API --> Cache[(Redis cache and streams)]
        Relay[Outbox relay] --> DB
        Relay --> Broker[(Dedicated Redis broker)]
        Broker --> Workers[Application workers]
        Workers --> DB
    end
    subgraph Execution infrastructure
        Controller[Execution controller] --> Sandboxes[Isolated learner runtimes]
        Controller --> Harness[Trusted assessment harness]
    end
    Workers --> Controller
    Controller --> API
    API --> Objects[(Object storage)]
    Controller --> Objects
    API --> OIDC[Identity provider]
```

Only ingress endpoints are public. PostgreSQL, Redis, controller endpoints, and monitoring backends are private. Sandbox networks cannot reach those services. Use distinct credentials for API, workers, relay, controller, backups, and CI, with permissions restricted to their duties.

Local development uses Compose and small fixture jobs. Production begins with one region, application services, durable storage, and separate execution capacity. Prefer managed PostgreSQL and object storage if the budget permits; self-hosting requires explicit backup and restore ownership. A single application host remains a failure domain. This design does not claim high availability from Compose alone.

### 15.1 Proposed pilot limits and objectives

The following values are starting assumptions for load tests and cost estimates. They are not measured performance or contractual promises.

| Item | Initial target or limit |
| --- | --- |
| Active browsing workload | 100 concurrent authenticated users |
| Engineering admission | 10 concurrent runs globally, 1 per learner |
| Runtime allocation ceiling | 2 vCPU and 1 GiB RAM per run; validate compiler peak memory |
| Time limits | 120 seconds compilation, 30 seconds execution, 180 seconds total active job deadline including provisioning |
| Queue deadline | 5 minutes, then a visible retryable capacity error |
| User compute budget | 60 CPU-minutes per day, adjustable after pilot measurement |
| Output and temporary disk | 1 MiB streamed log output, 50 MiB collected artifacts, 512 MiB scratch per run |
| Ordinary API latency | p95 under 500 ms at the stated browsing workload, excluding uploads and engineering runs |
| Run wait time | p95 under 30 seconds while admission remains within tested capacity |
| Progression delay | p95 under 5 seconds from accepted grade to updated progress |
| Platform availability objective | 99.5% monthly for core learning APIs |
| Recovery point and time | At most 15 minutes of durable data loss and restore within 4 hours |

Ten maximum-sized runtimes imply up to 20 allocated vCPU and 10 GiB of runtime RAM before controller, compiler variation, OS, and storage overhead. This is an allocation estimate, not a recommended server specification. Measure actual execution duration and memory, reserve headroom, and lower admission when capacity is unavailable. Compilation and runtime use share the job’s deadline; retries do not reset the total budget.

Reserve worst-case quota before dispatch and settle against trusted usage afterward. Release unused reservations on terminal states. Infrastructure retries count toward platform cost; the pilot policy does not charge learners for an infrastructure-only failed attempt. Keep an emergency global execution disable switch while leaving learning content available.

### 15.2 Backups and recovery

Use PostgreSQL backups with continuous recovery data sufficient for the recovery-point target, object versioning or equivalent protected copies, and repository backups when Git hosting is added. Store backups outside the primary host’s failure domain. Document recovery order: database, referenced objects, API, broker/workers, then execution admission.

After restore, reconcile jobs, object references, outbox state, and quota reservations before accepting new work. Replaying notifications or rewards must remain idempotent. Conduct a restore exercise before the public pilot and periodically afterward; a backup-success log alone does not establish recoverability.

### 15.3 Observability

Propagate request, project, submission, job, and attempt identifiers through structured logs and traces. Exclude credentials, source bodies, and sensitive assessment content from routine logs. Record:

- API latency, error rate, authentication failures, and denied resource access.
- Queue age, admission rejections, provisioning latency, active runtimes, lease expiry, and orphan cleanup.
- Completion rate separated into learner failures, timeouts, and infrastructure failures.
- Outbox backlog, consumer retries, duplicate deliveries, and progression delay.
- Database health, backup age, storage growth, and cost per run and active learner.

Prometheus and Grafana can provide metrics and dashboards; use structured centralized logs and trace correlation alongside them. Alert when an outbox backlog grows, a runtime survives its deadline, backups exceed their age target, or cost exceeds its configured budget. Operators need actions to cancel jobs, disable an environment, replay a failed event, and revoke an account, all audited.

## 16 Failure behavior

| Failure | System response | Learner experience |
| --- | --- | --- |
| Duplicate creation request | Resolve the idempotency key to the original resource | Same job or submission returned |
| Broker unavailable | Keep committed work and outbox records; retry publication | Accepted job remains queued with current status |
| Broker loses queued messages | Reconciler redispatches eligible database jobs | Delayed work without duplicate results |
| Worker or controller lost | Lease expiry triggers fencing, cleanup, and bounded retry | Recovering status or infrastructure error |
| Compiler error or invalid controller output | Capture bounded diagnostics; do not retry automatically | Actionable feedback tied to the submitted snapshot |
| Simulation exceeds budget | Terminate sandbox and finalize usage | Timeout with recorded limit |
| Object upload fails | Retry within the active deadline; do not accept incomplete evidence | Result pending or infrastructure failure |
| Database unavailable | Reject new admissions; controllers obey existing leases and deadlines | Temporary unavailable response; no fabricated success |
| Client disconnects | Continue job within limits; support snapshot and stream resync | Reconnect and recover status |
| Progression worker fails | Preserve grade and retry completion event | Grade visible; rewards pending |
| Two clients save the same revision | Accept one update and reject the stale revision | Conflict with local edits preserved |
| Environment is retired | Block new launches; preserve historical references | Explanation and explicit migration path |

## 17 Delivery plan and verification

### 17.1 Implementation order

1. **Foundation:** bootstrap module boundaries, migrations, identity integration, permissions, typed API contracts, logging, and CI. Build public Home, About, catalog, Contact, and the learner shell.
2. **Learning and projects:** publish one course version, enrollment, lessons, private projects, autosave, and immutable snapshots. Add minimum publishing and support controls.
3. **Engineering prototype:** validate Monaco, sandbox compatibility, compiler image, motor harness, quotas, leases, cancellation, and artifact collection.
4. **Complete pilot journey:** connect authoritative assessment, transactional events, basic XP, cross-device readback, and optional publication.
5. **Launch readiness:** run load, recovery, authorization, accessibility, and restore checks; confirm operational ownership and budget.
6. **Expansion:** add languages, richer labs, repository integration, quests, instructor workflows, community, and commerce only after pilot evidence supports them.

### 17.2 Required verification

| Area | Acceptance evidence |
| --- | --- |
| Permissions | A user cannot read or modify another user’s project, artifacts, streams, or submissions by changing an ID |
| Sandbox | Submitted code cannot access host files, internal services, credentials, or another runtime; resource limits terminate abusive jobs |
| Duplicate delivery | Repeating the request or event creates one authoritative job result and one eligible reward |
| Recovery | Killing a controller or losing broker data leads to bounded recovery without orphan compute or duplicate effects |
| Cancellation | A cancellation race has one terminal outcome and no runtime continues beyond its lease or deadline |
| Assessment integrity | Altering stdout, artifacts, or client messages cannot supply an authoritative pass verdict |
| Reproducibility | The same snapshot and versioned lab reproduce rubric metrics within declared tolerances |
| Content versioning | Publishing a new course does not silently alter an existing enrollment or submission |
| Cross-device continuity | A mobile client can read the desktop-created project, job result, and progress after reconnecting |
| Client accessibility | Keyboard navigation, focus, labels, text scaling, and editor alternatives work in supported clients |
| Operations | A restore exercise meets the agreed recovery targets and reconciles pending jobs and events |
| Performance and cost | Load tests satisfy the agreed pilot workload and produce an explicit cost-per-run estimate |

CI runs formatting and static checks, domain tests, PostgreSQL-backed transaction and authorization tests, API contract compatibility checks, and Flutter widget tests. End-to-end tests cover the core journey. Sandbox abuse, failover, and restore exercises run in disposable environments separate from production.

Deploy immutable application and toolchain images. Use backward-compatible database expansion before code rollout and remove old fields only after all clients and workers have migrated. Rollback application code independently where possible; schema and content rollback require a recorded migration plan. Published environment digests do not change during deployment.

## 18 Future extension contracts

- **Git:** Repository adapters map an external repository and immutable commit to a Project and SourceSnapshot. Git credentials stay in a controlled integration service; clone and fetch operations enforce size, host, and URL policies. The project model does not require a specific hosting provider.
- **Commerce:** Payment events are authenticated and deduplicated. Orders, payments, refunds, and Entitlements have separate lifecycles. A browser checkout redirect cannot grant access; the backend records verified provider state first.
- **Credentials:** Issue certificates against versioned completion requirements and authoritative evidence. Provide a public verification identifier and revocation state.
- **Community:** Posts and shared project content require reporting, moderation, permissions, and publication controls before a public feed launches.
- **Institutions:** Introduce Organization and Membership with explicit resource ownership, administrative scope, and tenant isolation. Do not infer institutional access from email domains alone.
- **Persistent IDE and robotics:** Add session reservations, volume ownership, idle reclamation, interactive control leases, and optional remote rendering. Scale these separately from short grading jobs.

## 19 Decisions to confirm before implementation

| Decision | Baseline in this document | Confirmation needed |
| --- | --- | --- |
| Pilot audience | Individual learners, first-party content | Whether teams or institutions are required at launch |
| Public rendering | Astro alongside Flutter | Acceptance of the separate public frontend |
| Identity | OIDC with browser sessions and native PKCE | Provider, account recovery, and native revocation integration |
| Execution isolation | Dedicated hosts, gVisor candidate | Compatibility, threat-model review, and operational support |
| First course and lab | C++ DC motor controller | Course outcomes, model parameters, rubric, and supported compiler |
| Pilot capacity | 100 browsing users, 10 concurrent runs | Actual demand, hosting region, budget, and load-test results |
| Recovery and retention | Proposed targets in sections 14 and 15 | Product policy, infrastructure capability, and operational owner |
| Content operations | Minimal instructor and operator tooling | Who authors, publishes, grades exceptions, and supports learners |

Implementation starts with the foundation and first course contracts. Public execution opens only after the sandbox, permissions, recovery behavior, and authoritative grading path meet the verification criteria above.


