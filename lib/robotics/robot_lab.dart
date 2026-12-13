import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../design_system/adventure_theme.dart';
import '../preview/studio.dart';
import 'robot_model.dart';
import 'robot_scene.dart';
import '../labs/signal_plot.dart';

class RobotLabScreen extends StatefulWidget {
  const RobotLabScreen({
    super.key,
    required this.studio,
    this.courseId = 'robotics',
  });
  final PreviewStudio studio;
  final String courseId;
  @override
  State<RobotLabScreen> createState() => _RobotLabScreenState();
}

class _RobotLabScreenState extends State<RobotLabScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _robot = RobotLabModel();
  late final Ticker _ticker = createTicker(_tick);
  Duration? _previous;
  bool _running = false, _grid = true, _axes = true, _trail = true;
  double _azimuth = .85, _elevation = .62, _distance = 7.2, _pinchStart = 7.2;
  late final TextEditingController _code = TextEditingController(
    text: widget.studio.labFor(widget.courseId).files['controller.py'] ?? '',
  );
  String _channel = 'x';
  String _part = 'base_link';
  String _task = 'Manual inspection';
  final Set<String> _sensors = {'Odometry wheels', 'IMU', 'LiDAR'};
  static const sensorChoices = [
    'Odometry wheels',
    'IMU',
    'RGB camera',
    'Depth camera',
    'LiDAR',
    'IR',
    'Ultrasonic',
  ];
  static const taskChoices = [
    'Manual inspection',
    'Obstacle avoidance',
    'Localization',
    'Mapping',
    'SLAM',
    'LIO',
    'VIO',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final configuration = widget.studio
        .labFor(widget.courseId)
        .robotConfiguration;
    final savedSensors = configuration['sensors'];
    if (savedSensors is List) {
      _sensors
        ..clear()
        ..addAll(
          savedSensors.whereType<String>().where(sensorChoices.contains),
        );
    }
    if (taskChoices.contains(configuration['task'])) {
      _task = configuration['task'] as String;
    }
    _robot.choose(
      RobotKind.values
              .where((kind) => kind.name == widget.studio.robotChoice)
              .firstOrNull ??
          RobotKind.rover,
    );
    _robot.command(speed: .35);
  }

  void _saveConfiguration() {
    widget.studio.labFor(widget.courseId).robotConfiguration
      ..['sensors'] = _sensors.toList()
      ..['task'] = _task;
    widget.studio.saveLab();
  }

  void _tick(Duration elapsed) {
    final dt = _previous == null
        ? 0.0
        : (elapsed - _previous!).inMicroseconds / 1000000;
    _previous = elapsed;
    _robot.step(dt);
  }

  void _pause() {
    _ticker.stop();
    _previous = null;
    if (mounted) setState(() => _running = false);
  }

  void _play() {
    setState(() => _running = true);
    _previous = null;
    _ticker.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _running) _pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _code.dispose();
    _robot.dispose();
    super.dispose();
  }

  void _choose(RobotKind value) {
    _pause();
    _robot.choose(value);
    _robot.command(speed: .35);
    widget.studio.chooseRobot(value.name);
    setState(() => _part = 'base_link');
  }

  void _cameraReset() => setState(() {
    _azimuth = .85;
    _elevation = .62;
    _distance = 7.2;
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Robot lab'),
      actions: [
        IconButton(
          tooltip: 'About this lab',
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('A local robotics viewport'),
              content: const SingleChildScrollView(
                child: Text(
                  'Choose a robot, orbit the camera, and inspect its pose. Mobile bases use ideal planar body kinematics with simple footprint collision checks. Mecanum, swerve, and omni bases also allow sideways motion; individual wheel dynamics are not simulated. The arm uses forward kinematics from its joint angles.\n\nThis is not a Gazebo physics engine or a live RViz/ROS session. Sensor selections add visible hardware, not sensor readings. There is no URDF import, gravity, friction model, or learner-code execution. Arm collision checking and inverse kinematics are not implemented.',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
          icon: const Icon(Icons.info_outline),
        ),
      ],
    ),
    body: AdventureBackdrop(
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return ListenableBuilder(
              listenable: _robot,
              builder: (context, _) {
                final controls = Padding(
                  padding: const EdgeInsets.all(16),
                  child: _controls(context),
                );
                if (constraints.maxWidth >= 1050 &&
                    MediaQuery.textScalerOf(context).scale(1) < 1.5) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
                          child: _viewport(),
                        ),
                      ),
                      SizedBox(
                        width: 340,
                        child: SingleChildScrollView(child: controls),
                      ),
                    ],
                  );
                }
                return SingleChildScrollView(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                          height: constraints.maxHeight
                              .clamp(300, 430)
                              .toDouble(),
                          child: _viewport(),
                        ),
                      ),
                      controls,
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    ),
  );
  Widget _viewport() => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              GestureBinding.instance.pointerSignalResolver.register(event, (
                _,
              ) {
                setState(
                  () => _distance = (_distance + event.scrollDelta.dy * .01)
                      .clamp(4.5, 13),
                );
              });
            }
          },
          child: GestureDetector(
            key: const ValueKey('robot-viewport'),
            onScaleStart: (_) => _pinchStart = _distance,
            onScaleUpdate: (details) => setState(() {
              if (details.pointerCount > 1) {
                _distance = (_pinchStart / details.scale).clamp(4.5, 13);
              } else {
                _azimuth -= details.focalPointDelta.dx * .009;
                _elevation = (_elevation + details.focalPointDelta.dy * .007)
                    .clamp(.2, 1.5);
              }
            }),
            child: Semantics(
              label:
                  'Interactive 3D ${_robot.kind != RobotKind.arm ? "wheeled robot" : "robot arm"} viewport. Drag to orbit; use the camera buttons to zoom or change view.',
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: RobotScenePainter(
                    robot: _robot,
                    azimuth: _azimuth,
                    elevation: _elevation,
                    distance: _distance,
                    grid: _grid,
                    axes: _axes,
                    trail: _trail,
                    selectedPart: _part,
                    sensors: _sensors,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Align(
            alignment: Alignment.topLeft,
            child: Material(
              color: AdventureColors.night.withValues(alpha: .9),
              borderRadius: BorderRadius.circular(16),
              child: Wrap(
                children: [
                  IconButton(
                    tooltip: 'Orbit view',
                    onPressed: _cameraReset,
                    icon: const Icon(Icons.view_in_ar),
                  ),
                  IconButton(
                    tooltip: 'Top view',
                    onPressed: () => setState(() => _elevation = 1.5),
                    icon: const Icon(Icons.grid_on),
                  ),
                  IconButton(
                    tooltip: 'Front view',
                    onPressed: () => setState(() {
                      _azimuth = 0;
                      _elevation = .2;
                    }),
                    icon: const Icon(Icons.crop_landscape),
                  ),
                  IconButton(
                    tooltip: 'Zoom closer',
                    onPressed: () => setState(
                      () => _distance = (_distance - .7).clamp(4.5, 13),
                    ),
                    icon: const Icon(Icons.add),
                  ),
                  IconButton(
                    tooltip: 'Zoom farther',
                    onPressed: () => setState(
                      () => _distance = (_distance + .7).clamp(4.5, 13),
                    ),
                    icon: const Icon(Icons.remove),
                  ),
                  IconButton(
                    tooltip: 'Reset camera',
                    onPressed: _cameraReset,
                    icon: const Icon(Icons.center_focus_strong),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 14,
          bottom: 14,
          right: 14,
          child: IgnorePointer(
            child: Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                _tag('LOCAL KINEMATICS'),
                _tag('Grid: 0.5 m'),
                _tag(
                  _robot.kind != RobotKind.arm
                      ? (_running ? 'Running' : 'Paused')
                      : 'Joint inspection',
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  Widget _tag(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: AdventureColors.night.withValues(alpha: .9),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: const TextStyle(color: AdventureColors.parchment, fontSize: 11),
    ),
  );
  Widget _controls(BuildContext context) {
    final tool = _robot.armPoints.last;
    final parts = _robot.kind != RobotKind.arm
        ? ['base_link', 'left_wheel', 'right_wheel', 'sensor', 'caster']
        : ['base_link', 'shoulder', 'upper_arm', 'elbow', 'forearm', 'gripper'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'THE WORKSHOP · ROBOTICS',
          style: TextStyle(
            color: AdventureColors.gold,
            fontSize: 11,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Choose your machine.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 20),
        DropdownButtonFormField<RobotKind>(
          key: ValueKey(_robot.kind),
          initialValue: _robot.kind,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Robot model'),
          items: RobotKind.values
              .map(
                (kind) =>
                    DropdownMenuItem(value: kind, child: Text(kind.label)),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) _choose(value);
          },
        ),
        const SizedBox(height: 20),
        if (_robot.kind != RobotKind.arm) ...[
          _slider(
            'Drive speed',
            _robot.forward,
            -.8,
            .8,
            32,
            '${_robot.forward.toStringAsFixed(2)} m/s',
            (v) => _robot.command(speed: v),
          ),
          if (_robot.kind.holonomic)
            _slider(
              'Sideways speed',
              _robot.sideways,
              -.8,
              .8,
              32,
              '${_robot.sideways.toStringAsFixed(2)} m/s',
              (v) => _robot.command(lateral: v),
            ),
          _slider(
            'Turn rate',
            _robot.turn,
            -1.5,
            1.5,
            30,
            '${_robot.turn.toStringAsFixed(2)} rad/s',
            (v) => _robot.command(steering: v),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: _running ? _pause : _play,
                icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                label: Text(_running ? 'Pause robot' : 'Run robot'),
              ),
              OutlinedButton(
                onPressed: () => _robot.step(.05),
                child: const Text('Step 50 ms'),
              ),
            ],
          ),
          if (_robot.blocked)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Movement blocked by the boundary or an obstacle. Turn or reverse to move away.',
                style: TextStyle(color: AdventureColors.gold),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Position: x ${_robot.x.toStringAsFixed(2)} m · y ${_robot.y.toStringAsFixed(2)} m',
          ),
          Text(
            'Heading: ${(_robot.heading * 180 / math.pi).toStringAsFixed(1)}°',
          ),
          Text('Elapsed: ${_robot.elapsed.toStringAsFixed(2)} s'),
        ] else ...[
          _slider(
            'Base rotation',
            _robot.base,
            -math.pi,
            math.pi,
            72,
            '${(_robot.base * 180 / math.pi).round()}°',
            (v) => _robot.joint(yaw: v),
          ),
          _slider(
            'Shoulder',
            _robot.shoulder,
            .2,
            1.4,
            48,
            '${(_robot.shoulder * 180 / math.pi).round()}°',
            (v) => _robot.joint(lift: v),
          ),
          _slider(
            'Elbow',
            _robot.elbow,
            -.8,
            1.4,
            44,
            '${(_robot.elbow * 180 / math.pi).round()}°',
            (v) => _robot.joint(bend: v),
          ),
          _slider(
            'Gripper opening',
            _robot.gripper,
            0,
            1,
            20,
            '${(_robot.gripper * 100).round()}%',
            (v) => _robot.joint(opening: v),
          ),
          Text(
            'Tool position\nx ${tool.x.toStringAsFixed(2)} m · y ${tool.y.toStringAsFixed(2)} m · z ${tool.z.toStringAsFixed(2)} m',
          ),
        ],
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: () {
            _pause();
            _robot.reset();
            _robot.command(speed: .35);
          },
          icon: const Icon(Icons.restart_alt),
          label: const Text('Reset robot'),
        ),
        const Divider(height: 32),
        Text(
          'Controller source',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('robot-controller-code'),
          controller: _code,
          minLines: 7,
          maxLines: 12,
          maxLength: 20000,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          decoration: const InputDecoration(labelText: 'controller.py'),
          onChanged: (value) {
            widget.studio.labFor(widget.courseId).files['controller.py'] =
                value;
            widget.studio.labFor(widget.courseId).reviewed = false;
            widget.studio.saveLab();
          },
        ),
        const Text(
          'Draft saved locally. Code execution is not connected; the controls above drive the local kinematic model.',
          style: TextStyle(color: AdventureColors.muted, fontSize: 12),
        ),
        if (_robot.kind != RobotKind.arm) ...[
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            children: ['x', 'y', 'heading']
                .map(
                  (name) => ChoiceChip(
                    label: Text(name),
                    selected: _channel == name,
                    onSelected: (_) => setState(() => _channel = name),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          SignalPlot(
            samples: _robot.telemetry
                .map(
                  (s) => Offset(
                    s.$1,
                    _channel == 'x'
                        ? s.$2
                        : _channel == 'y'
                        ? s.$3
                        : s.$4,
                  ),
                )
                .toList(),
            xLabel: 'time (s)',
            yLabel: _channel == 'heading' ? 'heading (rad)' : '$_channel (m)',
          ),
        ],
        const Divider(height: 32),
        Text('Sensor suite', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: sensorChoices
              .map(
                (sensor) => FilterChip(
                  label: Text(sensor),
                  selected: _sensors.contains(sensor),
                  onSelected: (enabled) => setState(() {
                    if (enabled) {
                      _sensors.add(sensor);
                    } else {
                      _sensors.remove(sensor);
                    }
                    _saveConfiguration();
                  }),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 20),
        DropdownButtonFormField<String>(
          initialValue: _task,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Learning task'),
          items: taskChoices
              .map((task) => DropdownMenuItem(value: task, child: Text(task)))
              .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => _task = value);
              _saveConfiguration();
            }
          },
        ),
        const SizedBox(height: 10),
        if (_task != 'Manual inspection')
          Text(
            _task == 'LIO'
                ? 'LiDAR + IMU odometry. Requires a connected perception runtime.'
                : _task == 'VIO'
                ? 'Camera + IMU odometry. Requires a connected perception runtime.'
                : '$_task requires controller or perception execution. This viewport currently shows manual kinematics and ground-truth pose.',
            style: const TextStyle(color: AdventureColors.gold, fontSize: 12),
          ),
        const SizedBox(height: 20),

        DropdownButtonFormField<String>(
          key: ValueKey('${_robot.kind.name}:$_part'),
          initialValue: _part,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Highlight a link'),
          items: parts
              .map((p) => DropdownMenuItem(value: p, child: Text(p)))
              .toList(),
          onChanged: (value) {
            if (value != null) setState(() => _part = value);
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Ground grid'),
          value: _grid,
          onChanged: (v) => setState(() => _grid = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Coordinate axes'),
          subtitle: const Text('X red · Y green · Z blue'),
          value: _axes,
          onChanged: (v) => setState(() => _axes = v),
        ),
        if (_robot.kind != RobotKind.arm)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Motion trail'),
            value: _trail,
            onChanged: (v) => setState(() => _trail = v),
          ),
        const SizedBox(height: 16),
        const LumaNote(
          message: 'Drag the scene to orbit. Try equal wheel motion, then add a turn. For the arm, change one joint at a time and watch the tool position.',
        ),
        const SizedBox(height: 12),
        const Text(
          'Local visualization · No ROS/Gazebo connection or learner-code execution.',
          style: TextStyle(color: AdventureColors.muted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _slider(
    String title,
    double value,
    double min,
    double max,
    int divisions,
    String label,
    ValueChanged<double> changed,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$title · $label'),
      Semantics(
        label: title,
        child: Slider(
          key: ValueKey(title),
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          label: label,
          onChanged: changed,
        ),
      ),
    ],
  );
}
