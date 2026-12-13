# Learnable Architecture Review and Implementation Decisions

**Draft for review • 26 November 2026**

Learnable’s proposed architecture has a sound foundation: one identity, a modular application backend, separate engineering execution infrastructure, versioned learning resources, and assessment-driven progression. The main changes needed are a separate public web delivery approach, explicit rules for permissions and execution recovery, and a smaller first release that proves the complete learning workflow.

**Review recommendation:** retain the overall direction and revise the boundaries below before treating it as an implementation specification. This review covers the supplied product and architecture proposal; it is not a code or infrastructure audit.

# 1 What to retain

- Keep public discovery, learner, instructor, and operator experiences distinct while sharing identity and backend capabilities.
- Keep FastAPI as a modular monolith, with PostgreSQL as the authoritative application store.
- Run submitted code and simulations outside the application server’s trust boundary.
- Keep assessment evidence separate from XP and achievements.
- Version courses, lab definitions, assessment rules, and execution environments.
- Adapt features to device capabilities rather than requiring identical desktop and mobile interfaces.

Four experiences do not require four independently deployed applications. Likewise, a domain module does not need its own service. Keep modules together until isolation, load, or operational ownership creates a concrete reason to separate them.

# 2 Findings in priority order

**P0** means resolve before accepting untrusted workloads or issuing authoritative results. **P1** means resolve before implementing the affected feature. **P2** means simplify or defer to control initial scope.

| Priority | Finding | Proposed change |
| --- | --- | --- |
| P0 | Execution isolation is described but not specified | Choose a sandbox boundary and define resource, network, credential, and cleanup policies |
| P0 | Roles alone do not establish resource access | Check ownership, membership, enrollment, and entitlement on each operation |
| P0 | Duplicate jobs and events can duplicate effects | Use durable job state, attempt identifiers, idempotent consumers, and database uniqueness constraints |
| P0 | Grades are not bound to an immutable submission | Record source snapshot, environment, assessment version, and authoritative evaluator result |
| P1 | Flutter is proposed for both public content and application UI | Deliver public content as indexable HTML and retain Flutter for the authenticated product |
| P1 | Workspace and simulation lifecycles are incomplete | Define cancellation, expiry, reconnection, concurrent editing, and worker recovery |
| P1 | Engineering validation arrives too late | Build one small end-to-end lab before broad progression and repository features |
| P1 | Content and operational workflows are deferred too far | Include minimal publishing, account support, and job operations in the pilot |
| P2 | The navigation and package structure anticipate the full platform | Start with fewer navigation destinations and extract packages when reuse justifies them |

# 3 Public website and application boundaries

Flutter’s documentation recommends HTML or a document-oriented approach for text-heavy public websites and notes that Flutter output does not align well with search engine indexing. That makes the public catalog, About, help content, and public portfolios a different delivery problem from the signed-in application. [Flutter Web FAQ](https://docs.flutter.dev/platform-integration/web/faq)

Use an HTML-rendering frontend for the public website and a Flutter application for the learner experience. Choose the public framework based on team experience; the important requirement is usable, indexable page content. Share API contracts, content, branding, and design tokens across the two interfaces.

| Experience | Proposed route boundary | Initial scope |
| --- | --- | --- |
| Public website | `/`, `/about`, `/courses`, `/labs`, `/projects`, `/contact`, `/help` | Discovery, published previews, support, and relevant policies |
| Learner application | `/app/*` | Dashboard, learning, projects, one lab, profile, settings |
| Instructor experience | `/teach/*` | Minimal course publishing and submission review when required |
| Operator experience | `/admin/*` | Account support, publication control, job inspection, audit history |

These paths are a proposed logical structure, not a requirement for one deployment. Define redirects and deep links explicitly so a public course page can lead through sign-in to the correct enrollment or lesson.

Keep the complete sitemap as a product inventory, but reduce the initial navigation. Learning and Library can share one destination; Quests and Challenges can begin within Progress; repositories and workspace actions can live inside Projects. Publish Community, Pricing, and Instructors pages when their content and workflows exist.

The About direction is appropriate. Show verified team information, describe the mission in present tense, and label roadmap items as planned. The production Contact form needs validation, submission persistence or delivery tracking, abuse controls, accessible error states, and a confirmation reference. “Copy message” is a preview interaction, not a completed contact workflow. Keep service status available independently of the main application.

# 4 Flutter structure and browser integrations

Web, Android, and iOS are deployment targets. Tablet is a responsive form factor. Start with one Flutter application and feature folders; separate web and mobile entry points only when bootstrap, dependencies, or release requirements differ. A dozen packages at the start would add coordination work before their boundaries are proven.

Keep domain logic independent of widgets and HTTP clients. Introduce repositories and use cases where they encapsulate real behavior, rather than adding a pass-through layer for every endpoint. Choose one local persistence approach and define which data is cached, which actions work offline, and how queued changes reconcile.

Monaco’s own FAQ excludes mobile browsers and mobile web frameworks from supported platforms. The lightweight mobile editor decision is therefore appropriate and also applies to the mobile-browser experience. [Monaco Editor FAQ](https://github.com/microsoft/monaco-editor#faq)

Prototype the desktop editor bridge early. Validate keyboard shortcuts, focus, selection, accessibility, resizing, file saving, and terminal behavior in the browsers you intend to support. Define file version checks so edits from two devices cannot silently overwrite each other. Store projects durably; an open editor session should not be the only copy of unsaved work.

# 5 Execution isolation and job recovery

Separating execution hosts from the application server is necessary, but the scheduler and sandbox still need explicit security contracts. Docker documents the power of daemon access and warns against allowing untrusted inputs to control container creation. Never expose Docker socket access, arbitrary mounts, privileged mode, or unrestricted container configuration through learner requests. [Docker Engine security](https://docs.docker.com/engine/security/)

Evaluate a sandbox runtime such as gVisor or a suitable virtual-machine boundary for public execution. gVisor interposes an application kernel between workloads and the host, but compatibility and workload performance must be validated. Its protection also depends on which files and network access the sandbox receives. [gVisor security architecture](https://gvisor.dev/docs/architecture_guide/intro/)

Define the execution policy before opening the pilot:

- Allowlisted, versioned execution images with pinned digests and controlled dependency acquisition.
- Per-run CPU, memory, process, disk, output, and wall-clock limits.
- Per-user concurrency, daily compute budgets, queue admission, and idle-session limits.
- Network access denied by default, including application networks and infrastructure metadata endpoints.
- No application secrets or broad storage credentials inside learner workloads; use narrowly scoped artifact access.
- Sandbox teardown after success, failure, cancellation, timeout, or worker loss.

Keep the job record in PostgreSQL. Use the queue to deliver work and a trusted worker controller to provision the sandbox. A Celery task should not execute learner code directly inside the trusted worker process. Celery documents redelivery and recommends idempotent task behavior; acknowledgement settings alone do not provide complete recovery semantics. [Celery task documentation](https://docs.celeryq.dev/en/stable/userguide/tasks.html)

Use a lifecycle such as `queued → provisioning → running → succeeded | failed | timed_out | cancelled`. Track infrastructure failures separately from learner compilation or runtime errors. Every worker attempt needs a lease, heartbeat, and attempt identifier. Accept final results only from the currently authorized attempt, reconcile abandoned jobs, and ensure cancellation actually terminates the sandbox. Retrying a job must not create duplicate grades, rewards, or charges.

# 6 Domain model and authoritative results

The conceptual entities are a useful start, but the model needs immutable versions and explicit ownership before APIs are finalized.

| Domain | Records to define | Required invariant |
| --- | --- | --- |
| Learning | Course, CourseVersion, LessonVersion, Enrollment | An enrollment identifies the course version being studied |
| Projects | Project, ProjectMember, RepositoryLink, SourceSnapshot | Execution and submission refer to immutable source, not a moving branch |
| Engineering | EnvironmentVersion, WorkspaceSession, ExecutionJob, ExecutionAttempt, Artifact | Results identify the exact source and environment used |
| Assessment | AssessmentVersion, Submission, Evaluation, GradeRevision | Authoritative grades come from trusted evaluation and retain revision history |
| Progression | Completion, XPTransaction, RewardRuleVersion, QuestProgress | Reprocessing the same qualifying completion cannot award it twice |
| Access | RoleAssignment, ResourceMembership, Entitlement | A global role does not automatically grant access to every resource |
| Publication | PortfolioEntry, PublishedProjectVersion | Publishing exposes an explicit version and approved artifacts |

A project should exist independently of a Git provider. Start with project files and immutable snapshots if that satisfies the first lab; add repository integration behind an adapter. Avoid requiring every learner to connect an external Git account before completing a lesson.

For reproducible assessment, preserve the source hash or commit, toolchain image digest, lab and grader versions, dependency lockfiles, configuration, and random seed where applicable. Define tolerances for numerical comparisons and regrading policy. If an environment must be retired, retain its provenance and explain the compatibility change rather than silently replacing it.

Treat learner stdout and self-reported metrics as untrusted. A trusted evaluation path must derive or validate results against the submitted version. Keep hidden tests and grading authority outside the learner’s control. For the motor lab, the server should own the plant model, test inputs, and scoring rules.

Record the accepted assessment result and its outbox event in the same database transaction. The outbox still permits duplicate delivery, so consumers need idempotency. [Transactional outbox reliability](https://learn.microsoft.com/en-us/power-platform/architecture/reference-architectures/transactional-outbox-pattern#reliability)

Use both event identifiers for delivery deduplication and a business uniqueness rule for reward eligibility. For example, a first-completion reward can be unique for a learner, activity version, and reward rule. Append corrections or reversals to the XP ledger. Regrading, repeated submissions, and replaying events must have explicit reward behavior.

# 7 Permissions and realtime contracts

Combine backend role checks with resource-level rules: instructors edit courses they own or are assigned to; learners access projects through ownership or membership; course access checks enrollment and entitlement; operators receive explicit capabilities with audited actions. Institution support can be deferred, but decide whether the pilot is individual-only before embedding that assumption throughout ownership tables.

Define browser and native authentication separately while retaining one account identity. Specify credential storage, session expiry, account recovery, logout and revocation, and elevated access for operators. Apply permissions to artifact downloads, Git operations, execution requests, and WebSocket actions as well as REST endpoints.

WebSocket authentication is not sufficient authorization for every action. Validate browser origins, recheck resource access, handle session expiry, and limit connections and message sizes. OWASP explicitly recommends authorization during message processing and revoking active connections when sessions end. [OWASP WebSocket security](https://cheatsheetseries.owasp.org/cheatsheets/WebSocket_Security_Cheat_Sheet.html)

Extend the event contract with an event identifier, schema version, stream identifier, and correlation or job identifier. Define sequence ordering per stream, how long events remain replayable, and how clients obtain a fresh snapshot when replay is no longer possible. Keep durable job transitions separate from high-volume telemetry that may be sampled or dropped.

Multiple devices also require command semantics. Use command identifiers for retry-safe actions and a control lease or version check for conflicting simulation commands. Clarify whether closing a browser leaves a run active, how long sessions persist, and what happens when a learner loses connectivity.

# 8 Simulation scope and the first lab

A common engine adapter is a useful boundary, but pause, checkpoint, reset, and realtime control will not have identical meanings across engines. Define engine capabilities explicitly and let the interface expose only supported operations. Include telemetry units, sampling rates, simulation time, and reproducibility settings in each lab definition.

Telemetry is appropriate for the DC motor visualization. Do not make “no screenshots” a platform-wide rule: future graphical tools may require remote rendering or video. Defer that infrastructure until a selected lab needs it.

Use the DC motor lab as an early technical validation, with a deliberately small scope: one C or C++ control function, a deterministic motor model, fixed test scenarios, server-generated metrics, feedback, and one completion reward. Avoid a full terminal, debugger, arbitrary package installation, and MCU emulation in this first workflow.

Assess rise time, overshoot, settling behavior, steady-state error, and control limits against an explicit rubric. Treat the numerical controller lab and firmware emulation as separate milestones. Before committing to a firmware engine, validate the specific MCU, peripherals, timing behavior, and firmware build used by the course.

# 9 Revised delivery sequence

| Stage | Deliverable | Evidence required to proceed |
| --- | --- | --- |
| 1 Architecture validation | Editor bridge, selected sandbox, deterministic motor model, job recovery prototype | Editing works in target browsers; limits, cleanup, retries, and authoritative evaluation are demonstrated |
| 2 Learning pilot | Public discovery, sign-in, one course, project snapshot, motor lab, assessment, basic XP | A learner completes the full workflow and can inspect progress from another device |
| 3 Operational readiness | Minimal publishing and support tools, monitoring, restore procedure, quota enforcement | Operators can diagnose failed runs, restore durable data, revoke access, and control spend |
| 4 Product expansion | More courses and labs, Git integration, quests, portfolio publication | Pilot results support the added workflows and running costs |
| 5 Commercial expansion | Instructor workflows, payments, community, richer simulations | Entitlements, refunds, moderation, support, and capacity have defined owners and processes |

The existing roadmap delays the engineering workspace until after substantial RPG development. Reverse that dependency: prove the distinctive engineering workflow early, then expand progression around real learning evidence. Minimal instructor and operator functions are needed during the pilot even if full portals come later.

Keep Docker Compose for a bounded initial deployment if it meets the pilot’s availability needs. Document its failure domains and recovery procedure; separate execution machines do not make the platform highly available. Back up PostgreSQL, source snapshots, object artifacts, and Git data with defined retention and restore tests. Track queue delay, provisioning time, run success, orphaned sandboxes, and cost per active learner.

Set numeric targets for concurrency, acceptable wait time, runtime budgets, recovery time, and acceptable data loss before estimating capacity. The proposal currently has no workload or budget inputs, so infrastructure sizing and operating cost remain open.

# 10 Decisions for review

Mark each item accepted, revised, or deferred before producing the detailed implementation specification.

- [ ] Separate indexable public website delivery from the Flutter application.
- [ ] Keep one Flutter app initially and treat tablet as a responsive layout.
- [ ] Confirm the pilot audience and whether institutions or teams are in scope.
- [ ] Select the first lab, language, source snapshot approach, and grading rubric.
- [ ] Select and validate the execution sandbox, compute quotas, and network policy.
- [ ] Define job leases, cancellation, worker recovery, and duplicate-result handling.
- [ ] Define immutable content versions, authoritative assessment, regrading, and reward deduplication.
- [ ] Define browser and native authentication, resource permissions, and realtime recovery.
- [ ] Include minimal content publishing and operator support in the pilot.
- [ ] Set a pilot workload, operating budget, recovery targets, and measurable learning outcomes.

**Next deliverable:** a focused domain and service specification for one path: discover a course → enroll → create a project → save a source snapshot → run the lab → receive an assessment → record progress → explicitly publish a portfolio entry. Include entity relationships, permission rules, API payloads, event schemas, state transitions, and failure behavior. Public portfolio publication should require the learner’s deliberate choice.

