# Learnable System Design

Learnable helps people learn engineering by taking a course, writing code, running a lab, and getting feedback.

**Status: proposed production system with a connected frontend-only Flutter pilot.** The local preview covers welcome/profile, fullscreen map, course enrollment, introductory lesson and checkpoint, project creation, draft editing/saving, immutable snapshots, cancellable example runs, demo assessments and once-only demo XP, selected-file portfolio entries, preferences, and content/run-support previews. Browser profiles retain local preview data across reloads; guest/native data stays in memory. Runs use fixed example results and never compile C++; grades, rewards, and portfolio entries are local demonstrations. Real authentication, cross-device persistence, execution, authoritative grading, and online publication remain backend integration work.

**Approved UI direction:** the Aether Archipelago adventure theme applies throughout the product. See section 9 for the screen-to-feature mapping and interaction rules. The visual reference is [the adventure concept](design/learnable-adventure.html); the older concepts are superseded.

This guide explains the main parts and how they work together. The [technical reference](SYSTEM_DESIGN_REFERENCE.md) contains the full database, API, security, and deployment specifications. The [architecture review](learnable-architecture-review.md) explains the tradeoffs behind the proposal.

## 1. Product scope and integration pilot

### Confirmed course and lab requirements

The product includes **microcontrollers, electronics, robotics, control systems, software engineering, C and modern C++, embedded systems, YOLO, GPU pipelines, Flutter, OOP, Python, ROS 2, distributed systems, Linux, Git, and Docker**. The original motor-control pilot below is an integration milestone, not the full course list.

Every lesson should connect to practice exercises with objectives, starter files, steps, hints, and evidence criteria. Current catalog entries each provide one introductory lesson, checkpoint, and practice; full course sequences and authoritative assessment are outstanding.

| Subjects | Required learning experience |
| --- | --- |
| Robotics and control systems | Learner-written code connected to a 3D robot lab, with controls, sensor views, and response plots |
| ROS 2 | IDE-style workspace with two connected virtual machines, publishers/subscribers, terminals, and visible message traffic |
| Languages and OOP | Code editor, project files, execution, and rendered outputs appropriate to the lesson |
| Flutter | App-development workspace with editable Dart and a rendered app |
| Electronics, microcontrollers, embedded systems | A simulator built into Learnable: learner-selected hardware, visual wiring, code, and measurements. The user clarified that a Wokwi link or embedded Wokwi is not the intended experience |
| Distributed systems and Linux | Computer-lab workspace with machine sessions, networking, commands, and observable system behavior |
| YOLO and GPU pipelines | Project execution with detection/processing outputs and relevant performance/data plots |
| Git and Docker | Practical repository and container exercises in the computer lab |

Robot scope includes differential, mecanum, swerve, and omni drives; obstacle avoidance, localization, mapping, SLAM; odometry wheels, IMU, RGB/depth cameras, LiDAR, IR, and ultrasonic; LiDAR-inertial odometry (LIO) and visual-inertial odometry (VIO). Learners choose the platform and sensors. A manipulator is also available in the local viewport. Sensor selection alone does not implement a sensor stream or algorithm.

Graph/data visualization and electronics simulation belong within appropriate lessons and labs. The current frontend includes robot pose telemetry, a local DC circuit builder and GPIO sequence runner, an ideal RC charging experiment, and plots from learner-supplied measurements. The circuit builder supports ten DC component models (resistor, LED, diode, switch, push button, potentiometer, light sensor, thermistor, voltmeter, ammeter) with ideal board outputs; it is not yet a full MCU emulator or general transient simulator. Other code execution, connected VMs, rendered Flutter apps, and perception runtimes still need integrations. The [README capability table](README.md#courses-and-labs) records what works locally.

Learners can also create their own components inside the app. A local component library stores named pins and validated resistor/diode networks, supports editing and JSON import/export, and is reusable across circuit labs. Placed instances retain an immutable copy of their definition, so later library changes preserve existing experiments. More general custom chip execution remains outside the current DC engine.

### Original production integration pilot

The first release should let one learner complete this journey:

1. Browse a course on the public website.
2. Sign in and enroll.
3. Read lessons and create a private project from starter code.
4. Edit C++ code on desktop and run a motor-control lab.
5. Submit the code for grading and receive feedback.
6. Earn experience points (XP) for a qualifying completion.
7. View saved work and results on another device.
8. Choose whether to publish a project version in a public portfolio.

Validate the production save/run/assessment pipeline with one course and one lab while building the broader frontend above. Include small staff screens for publishing courses and supporting learners. Team projects, payments, and social feeds remain outside this phase. The wider course and lab scope supersedes the original restriction to one language and a single motor lab.

## 2. The main parts

| Part | What it does | Proposed technology |
| --- | --- | --- |
| Public website | Shows course information and published portfolios before sign-in | Astro |
| Learner app | Shows lessons, the project editor, lab results, and progress | Flutter for web, Android, and iOS |
| Backend | Checks permissions, saves work, requests lab runs, and records grades | Python with FastAPI |
| Database | Stores structured records such as accounts, courses, jobs, and grades | PostgreSQL |
| File storage | Stores source-code copies, logs, and result files | S3-compatible object storage |
| Execution system | Compiles and runs learner code in restricted temporary environments | Separate Linux hosts; sandbox technology still to be validated |

The main connections are:

```text
Public website ──┐
                 ├── Backend ── Database and file storage
Learner app ─────┘       │
                        └── Background dispatch ── Execution system
```

Results return to the backend, where the app can read them. This is a simplified view; the technical reference describes the internal connections.

The public website is for discovering courses. The Flutter app is for studying and working on projects. Both use the same backend.

The backend starts as **one application**, with folders for accounts, courses, projects, lab runs, grading, and rewards. Those folders do not each need their own server.

Learner code runs on separate execution hosts because it may contain mistakes or unsafe behavior. Keeping it separate also helps course browsing remain responsive when labs are busy.

## 3. Example: running the motor-control lab

Imagine a learner editing C++ code that controls a simulated motor.

1. **Save:** The app sends the edited files to the backend.
2. **Freeze a copy:** When the learner presses Run, the backend saves a fixed copy of the code. This is called a **snapshot**. Later edits cannot change that run.
3. **Queue:** The backend checks access and available compute allowance, then records a **job**: a request to run that snapshot with a particular lab version.
4. **Execute:** The execution system compiles and runs the code inside a **sandbox**: a temporary environment with restricted access and limits on time, memory, and CPU use.
5. **Collect results:** The system saves output, errors, and simulation results. It then removes the sandbox.
6. **Display:** The app shows the result. Closing the app does not delete the saved project or immediately stop the job; the learner can reconnect to check it.

**Run and Submit have different purposes.** Run provides practice feedback. Submit creates a separate grading job using fixed assessment rules. Trusted grading code determines the result; a learner's program cannot award itself a passing grade by printing “passed.”

After a qualifying pass, the backend records completion and awards the eligible XP once. Retrying a request or processing a result twice must not award duplicate XP.

## 4. What do we save?

| Record | Plain meaning |
| --- | --- |
| User | The learner's account and profile |
| Course version | The exact lessons and requirements the learner enrolled in |
| Enrollment | The connection between a learner and a course version |
| Project | The learner's private working files |
| Snapshot | A fixed copy of a project's code at one point in time |
| Job | A request to execute a snapshot, with its status and results |
| Submission and grade | The code submitted for assessment and the trusted grading result |
| Completion and XP | What the learner completed and which rewards were earned |
| Portfolio entry | A specific project version the learner chose to make public |

The database stores these records and their relationships. File storage holds the larger files they refer to.

Courses, labs, and grading rules have versions so an update does not silently change an existing learner's requirements. Every graded submission identifies the exact code and rules used.

## 5. Supporting services, explained

These services help the main parts work reliably:

| Service | Why it exists |
| --- | --- |
| Sign-in provider | Handles login and account recovery. The backend still decides what each user may access. |
| Background workers and queue | Coordinate lab dispatch and process rewards or notifications without making a web request wait. The proposed tools are Celery and a dedicated Redis queue. |
| Cache and live updates | Speed up temporary reads and deliver live output. A separate Redis instance handles this; saved job status and grades remain in PostgreSQL. |

The database keeps a record of pending work so it can be recovered if a worker or queue fails. Background application workers coordinate execution; learner code runs only in the separate sandbox.

## 6. Rules that matter from the beginning

- **Projects are private by default.** Every read, edit, download, and run requires a backend permission check.
- **Publication is deliberate.** A learner selects the snapshot and files to share. Publishing never exposes the whole working project automatically.
- **Code runs with limits.** Sandboxes cannot access application secrets, internal services, or other learners' files. Runs stop when their limits expire.
- **Retries are safe.** Repeating the same request must not create duplicate jobs, grades, or eligible rewards.
- **Saved work survives a disconnect.** A closed browser does not become the only place a project or result existed.
- **Conflicting edits are visible.** If two devices edit an old file revision, preserve the local edits and ask the learner to resolve the conflict.
- **Failures are visible.** Show queued, running, failed, cancelled, or completed states. A saved grade can appear while its XP update is still pending.

Desktop web gets the main code-editing experience. Mobile supports lessons, project browsing, lightweight editing, and monitoring runs. Execution, grading, and official progress updates require a connection.

## 7. Build it in this order

| Step | Working result |
| --- | --- |
| 1. Foundation | Public pages, app navigation, sign-in, backend, database, and permission checks |
| 2. Learning and projects | One published course, enrollment, lessons, saved project files, and snapshots |
| 3. One working lab | Edit C++, run the motor simulation safely, cancel a run, and inspect results |
| 4. Complete the journey | Submit for grading, receive XP, view results on another device, and optionally publish a snapshot |
| 5. Prepare for launch | Verify access controls, sandbox limits, recovery, backups, accessibility, capacity, and cost |

Before implementation, confirm the first course's content and grading rules, the sign-in provider, hosting budget, and execution sandbox. Capacity and retention numbers in the reference are proposed starting points, not measured guarantees.

## 8. Where to find implementation details

Read the [technical reference](SYSTEM_DESIGN_REFERENCE.md) when working on a specific part:

| Task | Reference sections |
| --- | --- |
| Build screens and organize code | 4–6: routes, frontend, and backend modules |
| Define tables and API requests | 7–9: data model, access rules, and API contracts |
| Implement lab execution and grading | 10–12: job lifecycle, sandbox, assessment, and XP |
| Implement updates and file handling | 13–14: events, live connections, storage, and retention |
| Deploy and verify the system | 15–17: operations, failure handling, and acceptance checks |
| Review later features and open decisions | 18–19: extension contracts and decisions to confirm |

## 9. One adventure theme for the whole product

Use the approved fullscreen, code-drawn archipelago as the learner's home. Carry its night-sky backgrounds, parchment-colored headings, cyan and violet accents, warm gold details, framed panels, and Luma guidance into every feature. Engineering work keeps readable controls and precise labels inside this visual language.

Shared Flutter tokens and components live in `lib/design_system/`. `world_map_painter.dart` draws the Workshop, Archive tower, Observatory, and Portfolio Beacon with shared terrain, architecture, vegetation, and lighting. `realm_art.dart` reuses that renderer for destination scenes instead of maintaining separate icon-style illustrations. Desktop reading pages layer a content panel beside the island; phone layouts stack scene and content. Map pan/zoom/reset controls preserve alignment between artwork and interactive destinations. The Library and Journal use `LearningJourney` with a local `PreviewLearningApi` by default. Browser profiles, practice progress, projects, snapshots, runs, preferences, and portfolio entries are kept on that browser; native previews use memory. Enrollment, assessment results, and XP are explicitly local demonstrations, not authenticated identity or authoritative records. Public HTML pages should share these visual tokens when they are built.

### Places correspond to useful destinations

| Place / screen | Product capability | Required behavior |
| --- | --- | --- |
| World map | Dashboard and resume-learning entry point | Fullscreen scenery, labeled keyboard-accessible destinations, visible navigation alternative, current learning state, and contextual Luma guidance |
| Library / Archive | Course discovery, enrollment, and lesson reader | Course details, prerequisites, course version, enrollment state, readable lessons, and a resume action; the prototype currently exposes one introduction |
| Workshop | Private projects and engineering workspace | Create from starter C++, edit, save, inspect fixed source snapshots, Run for practice, Submit for assessment, inspect results, and cancel an active job |
| Observatory / Quest Journal | Learning progress, assessments, and rewards | Actual lesson and job states, grading feedback, qualifying completion, and XP; local practice and planned work must be labeled separately |
| Portfolio Beacon | Optional publication and learner portfolio | Preview the specific snapshot and files, confirm publishing, and allow unpublishing; drafts stay private |
| Traveler profile / Settings | Account, preferences, and accessibility | Real account information, sign-out, motion preference, readable text scaling, and connectivity status |
| Instructor / Operator screens | Publishing and support | Shared palette and components with compact, legible forms and tables; explicit permissions, errors, and confirmations |

Keep familiar feature names visible alongside themed place names. Learners should not have to decode fantasy terminology to find courses, save code, or understand an error. Navigation only opens working destinations. Planned features belong in clearly labeled roadmap content until their workflows exist.

### The main quest remains the engineering workflow

The course journey is **discover → enroll → learn → create a private project → save a snapshot → run the lab → submit for assessment → receive feedback and eligible XP → optionally publish**. The theme presents this journey; it does not replace any of these functions.

- The fan slider is a visual learning exercise. It does not execute C++, model a real motor, or produce a graded result.
- A practice question can mark the introduction complete in the local preview. It must not award official course completion, XP, or a certificate.
- Run and Submit remain separate, plainly named actions. Display the code snapshot associated with each result.
- Show saved, unsaved, saving, conflicting, and offline states near the editor. Preserve edits when saving fails.
- Show queued, provisioning, running, succeeded, failed, timed out, and cancelled jobs with text and an icon. Display compilation errors separately from infrastructure failures.
- Treat grading and reward processing separately. A recorded grade can have XP still pending; repeated submissions do not duplicate a first-completion reward.
- Publication is always deliberate and applies to a selected project version. Completing a quest never publishes a draft automatically.

### Layout, motion, and accessibility

Desktop uses a full-viewport map with floating navigation and quest details. Lessons use a focused reading column; the workshop uses file navigation, editor, and results panes. On phones, navigation stays reachable, quest details and content scroll, and workspace panes stack vertically. Mobile editing stays lightweight as specified in the technical reference.

Use serif display headings sparingly, readable sans-serif controls and body text, and monospace for code and telemetry. Do not place long lesson content on the map artwork. Keep status and errors readable on solid or near-opaque panels.

Use subtle arrival, hover, and completion motion. Honor reduced-motion preferences; essential state must remain understandable without animation. Buttons and map destinations need visible focus, accessible labels, keyboard operation, and touch-sized targets. Support text scaling and small landscape layouts. Use text and icons as well as color for success, locks, errors, and progress.

### Implementation sequence under this theme

1. **Implemented frontend preview:** connected learner workflow described above, plus profile/preferences and local staff previews. Every destination uses the adventure visual system. Empty states, failed/timed-out runs, cancellation, reload recovery, snapshot selection, and unpublishing are implemented locally.
2. **Next functional milestone:** sign-in, versioned enrollment, durable private projects, and saved progress, following the existing backend contracts.
3. **Engineering integration:** connect the existing editor, snapshot, cancellation, and result interfaces to real sandboxed motor lab execution.
4. **Verified progression:** authoritative submission and grading, retry-safe XP, cross-device results, and deliberate portfolio publication.
5. **Production pilot readiness:** connect publishing/support previews to permission-checked services; validate accessibility, backend failure recovery, and the acceptance checks in the reference.

Do not grow cosmetic rewards or empty destinations ahead of the working engineering loop. The backend, permission, execution, and assessment rules elsewhere in these documents remain the source of truth.
