# Learnable

A Flutter engineering-learning prototype with the approved Aether Archipelago adventure theme.

The app runs as a **frontend-only preview**, with no backend services required. The Library now has all 17 requested subjects, each with an authored introductory lesson, checkpoint, and lesson-linked practice. Labs include a local 3D robot viewport, a built-in circuit simulator, and subject-specific code workspaces. The earlier motor-control project/snapshot/assessment demonstration remains available as a pilot journey. Preferences and local content-publishing/run-support screens are also available.

Choose a traveler name and select **Enter preview**. Browser previews store the profile, practice progress, project drafts, snapshots, results, preferences, and portfolio entries in local storage on that browser; native previews retain them while the app runs. Guest progress stays in the current session. These are local preview profiles, not authenticated accounts. The fan is a visual exercise; it does not execute or grade learner code.

## Run and verify

```sh
flutter pub get
flutter run -d chrome --web-port 3000
flutter analyze
flutter test
```

For the earlier motor-control demonstration, use **Library → Enroll in preview course → Open your projects → Create project**. Edit the starter files, Save, Run, and Submit. The scenario selector previews success, tuning feedback, compilation failure, or timeout; active runs can be cancelled. **Portfolio preview** selects a fixed snapshot and individual files for a local showcase, which can be removed later. The Journal reflects progress and awards 100 demo XP once for a passed demo assessment.

The Workshop island also opens the introductory lesson. **Traveler menu → Preferences** contains reduced motion, larger text, Content studio, and Run monitor. All four map islands have native Flutter landmarks, trees, paths, lanterns, and floating terrain. Drag or pinch the map, or use zoom/reset controls; the island targets move with the scenery. Destination pages reuse the exact map island renderer: desktop reading screens keep the island beside a floating content panel, while phones stack the scene above the content. The workspace retains room for code and results. Reduced motion and text scaling remain supported. After changing application state structure, stop and relaunch the app if hot reload leaves an old session running.

Use `flutter run` to select a native target. `flutter build web` creates a shareable web build in `build/web`; serve that directory with an HTTP server. No Keycloak, PostgreSQL, or API startup is needed for this frontend.

## Design and implementation

### Courses and labs

Open **Library → choose a subject → Open practice lab**. The catalog covers microcontrollers, electronics, robotics, control systems, software engineering, C and modern C++, embedded systems, YOLO, GPU pipelines, Flutter, OOP, Python, ROS 2, distributed systems, Linux, Git, and Docker. Each currently has one starter lesson and exercise; the complete course curricula are not yet authored.

| Lab | Working locally | Remaining integration |
| --- | --- | --- |
| Robotics / control | Choose differential, mecanum, swerve, omni, or arm; orbit a code-drawn 3D model; manual kinematics, mobile footprint collisions, pose plots, controller drafts, sensor/task selection | Learner controller execution, dynamics, actual sensor streams, localization/mapping/SLAM/LIO/VIO algorithms |
| Electronics / MCU / embedded | **Open circuit simulator** stays inside Learnable. Place resistors, LEDs, diodes, switches, push buttons, potentiometers, light sensors, NTC thermistors, voltmeters, and ammeters; wire pins; select a virtual board; inspect solved DC voltage/current; write and run `sequence.gpio`; plot voltage. Separate RC charging bench supports voltage, resistance, and capacitance experiments | Full C/C++ firmware compilation, MCU emulation and peripherals, additional component models, arbitrary transient circuits |
| ROS 2 | Publisher/subscriber files, two-machine configuration and connection-state panels, lesson practice | Provisioned VMs, terminals, actual DDS traffic and topic inspection |
| Languages / OOP / software / YOLO / GPU | Editable multi-file projects, exercises, evidence, measurement plots | Compilers/interpreters, rendered project output, inference and GPU execution |
| Flutter | Dart source, app exercise, copy-to-DartPad handoff | Integrated compiler and app rendering; DartPad is external and unsynchronized |
| Distributed systems / Linux / Git / Docker | Computer-lab workspace, command notebooks, practice and evidence | Actual machine sessions and command execution |

The circuit simulator uses ideal outputs (Arduino Uno: 5 V; ESP32/Pico: 3.3 V), linear resistors, switch/button contacts, three-terminal potentiometers, light and temperature dependent resistors, meters, and piecewise diode models (LED: 2 V + 20 Ω; diode: 0.7 V + 1 Ω). The light sensor model is 10 kΩ at 100 lux with exponent 0.7; the NTC model is 10 kΩ at 25 °C with B = 3950 K. Meters use a 1 TΩ voltmeter input or a 0.01 Ω ammeter shunt. Board names select voltage, not an emulated processor. `SET D2 HIGH`, `SET D3 LOW`, and `WAIT 500` form a small **Learnable GPIO teaching language**, not a C++ interpreter. A sequence repeats until stopped; backgrounding pauses execution. Draft firmware files remain editable. There is no Wokwi dependency or outbound Wokwi link in the lab.

Plots use local robot/circuit calculations or the learner’s supplied two-column CSV measurements. No runner results are fabricated. Practice self-reviews record learner evidence and do not award verified grades or XP. Circuit wiring, GPIO code, measurement CSV, chosen robot/sensors/tasks, and exercise drafts are stored with the local preview profile; live traces are session-only.

### Learner-created components

In the circuit lab, choose **Add component → Create component**. Name the part, enter 2–8 unique pin names, and define up to 16 branches in its DC model. Saving adds it to **My components** and places a copy in the circuit. This library is shared across the local profile’s circuit labs. Edit definitions, copy their JSON, or import JSON through the same picker. Editing or deleting a library definition preserves existing placed copies and their wiring.

For example, a divider with pins `IN, OUT, GND` can use:

```text
R IN OUT 1000
R OUT GND 1000
```

Connect `IN` to 5 V and `GND` to ground: the unloaded `OUT` is 2.5 V. `R pin1 pin2 ohms` defines a resistor; `D anode cathode forward_volts series_ohms` defines a piecewise diode (for example, `D OUT GND 2 20`). Pin names are case-sensitive; comments start with `#`. Undefined pins, invalid values, unsupported syntax, and unused pins prevent saving. The simulator displays each custom pin’s voltage and each branch’s current. These are electrical network definitions, not arbitrary executable plugins: custom firmware, digital IC behavior, and time-dependent models remain future extensions.

- [System overview and theme-to-feature mapping](SYSTEM_DESIGN.md): product journey, approved theme, screen behavior, and delivery order.
- [Technical reference](SYSTEM_DESIGN_REFERENCE.md): target routes, APIs, permissions, execution, grading, and persistence.
- [Approved visual reference](design/learnable-adventure.html): fullscreen adventure concept. Earlier design concepts are superseded.
- `lib/design_system/`: shared theme, framed pages, Luma guidance, and code-drawn realm illustrations.
- `lib/preview/`: project/snapshot/run state, editor, portfolio, preferences, and staff previews.
- `lib/learning_journey.dart`: Library, Journal, progress state, and save feedback.
- `lib/learning/`: full subject catalog, introductory lessons, checkpoints, and course/practice navigation.
- `lib/labs/`: subject workspaces, exercises, DC circuit solver and builder, GPIO sequence runner, RC bench, and measurement plots.
- `lib/robotics/`: local kinematic models, native 3D renderer, robot controls, and pose plots.
- `lib/identity/preview_api.dart`: local preview profile and progress; the default data source.
- `lib/identity/welcome_screen.dart`: themed welcome and profile interfaces.
- `lib/world_map_painter.dart`: terrain and scenery drawn in Flutter.

The initial `backend/`, `compose.yaml`, and HTTP client scaffolding are disconnected from the default frontend. Real authentication, cross-device progress, server-backed projects, real C++ execution, authoritative grading/XP, and online portfolio publication remain future integration milestones. Run results are selectable fixtures, not calculations from the edited code. Local storage is only for preview data and must never be treated as proof of identity or an authoritative grade.
