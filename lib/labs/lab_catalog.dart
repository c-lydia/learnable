import 'circuit_model.dart';

enum LabKind { robotics, ros, programming, flutter, hardware, computer }

class PracticeSpec {
  const PracticeSpec(this.title, this.goal, this.steps, this.checks, this.hint);
  final String title, goal, hint;
  final List<String> steps, checks;
}

LabKind labKindFor(String course) => switch (course) {
  'robotics' || 'control-systems' => LabKind.robotics,
  'ros2' => LabKind.ros,
  'flutter' => LabKind.flutter,
  'electronics' || 'microcontrollers' || 'embedded-systems' => LabKind.hardware,
  'distributed-systems' || 'linux' || 'git' || 'docker' => LabKind.computer,
  _ => LabKind.programming,
};
String labTitle(LabKind kind) => switch (kind) {
  LabKind.robotics => 'Robot & control lab',
  LabKind.ros => 'ROS 2 · two-machine lab',
  LabKind.programming => 'Programming studio',
  LabKind.flutter => 'Flutter app studio',
  LabKind.hardware => 'Electronics & firmware lab',
  LabKind.computer => 'Computer lab',
};

const practices = <String, PracticeSpec>{
  'microcontrollers': PracticeSpec(
    'Make an LED respond',
    'Choose a board, wire an LED, and program a repeating output sequence.',
    [
      'Choose a board, LED, resistor, and switch in the built-in circuit lab.',
      'Connect D2 through the resistor and LED to GND; add the switch in series.',
      'Write a GPIO sequence, run it, and compare the LED and voltage trace with the switch open and closed.',
    ],
    [
      'I recorded the pin assignments.',
      'I observed the LED with the switch open and closed.',
      'I explained how the output sequence changes the voltage trace.',
    ],
    'The LED’s A pin is its anode; B is its cathode. Start with SET D2 HIGH and WAIT 500. GPIO sequences are a teaching language, not C++ firmware.',
  ),
  'electronics': PracticeSpec(
    'Predict, then measure',
    'Use Ohm’s law to predict current and compare it with a circuit experiment.',
    [
      'Choose a voltage and resistor value.',
      'Calculate current and resistor power.',
      'Build the circuit and compare observations with your calculation.',
    ],
    [
      'I recorded voltage, resistance, and units.',
      'I calculated current and power.',
      'I explained any difference between prediction and observation.',
    ],
    'Convert kilo-ohms to ohms before calculating current.',
  ),
  'robotics': PracticeSpec(
    'A motion in two frames',
    'Choose a robot and relate its controls to position and orientation.',
    [
      'Choose a base and sensor configuration.',
      'For a mobile base, compare straight motion and turning; for an arm, change one joint at a time.',
      'Write a controller and record the resulting motion when a code runner is available.',
    ],
    [
      'I identified the world and robot frames.',
      'I recorded how a control changed the pose.',
      'I distinguished manual kinematics from code-driven simulation.',
    ],
    'Use the coordinate axes and reset between experiments.',
  ),
  'control-systems': PracticeSpec(
    'Follow a target',
    'Write a bounded controller and compare target and measured response.',
    [
      'Define a target and an error calculation.',
      'Implement a bounded motor command in your controller file.',
      'Run against a connected model and plot target, measured value, and error.',
    ],
    [
      'I explained the sign of the error.',
      'I bounded the actuator command.',
      'I recorded response evidence and remaining error.',
    ],
    'The manual robot viewport does not execute the controller; use a connected runner for response evidence.',
  ),
  'software-engineering': PracticeSpec(
    'Make a change testable',
    'Build a small reading recorder with an explicit save/load contract.',
    [
      'Define the behavior of save and load.',
      'Separate storage from the calling code.',
      'Test round-trip storage and a failure path.',
    ],
    [
      'I wrote an observable requirement.',
      'I tested reading saved data back.',
      'I explained one failure behavior.',
    ],
    'Test behavior rather than private helper names.',
  ),
  'c-cpp': PracticeSpec(
    'Own a sequence of readings',
    'Build a small program that stores readings and calculates their average.',
    [
      'Choose C or C++ and define the ownership of the readings.',
      'Handle an empty sequence.',
      'Compile and test normal and empty input in an execution environment.',
    ],
    [
      'I explained who owns the memory.',
      'I handled empty input.',
      'I recorded the outputs of both cases.',
    ],
    'For C++, a standard container can own the elements for you.',
  ),
  'embedded-systems': PracticeSpec(
    'An explicit device state machine',
    'Implement Idle, Running, and Fault states for a small virtual device.',
    [
      'Choose hardware and name the events.',
      'Implement the allowed state transitions.',
      'Test stop, fault, and reset events in the simulator.',
    ],
    [
      'I listed valid state transitions.',
      'I prevented an invalid transition.',
      'I recorded a fault and recovery sequence.',
    ],
    'Keep state changes separate from hardware reads and writes.',
  ),
  'yolo': PracticeSpec(
    'Inspect detections',
    'Load an image in a detection project and inspect boxes, labels, and scores.',
    [
      'Select a model and labeled test images in an inference environment.',
      'Compare predictions at two confidence thresholds.',
      'Record one false positive or missed object.',
    ],
    [
      'I recorded the model and input.',
      'I compared two thresholds.',
      'I explained a prediction error.',
    ],
    'A confidence threshold filters scores; it does not prove correctness.',
  ),
  'gpu-pipeline': PracticeSpec(
    'Find the bottleneck',
    'Measure a pipeline rather than timing only its kernel.',
    [
      'Create a small array-processing workload.',
      'Time preparation, transfers, compute, and result handling.',
      'Compare stage times with total latency.',
    ],
    [
      'I recorded data size and environment.',
      'I accounted for asynchronous completion.',
      'I identified the dominant stage.',
    ],
    'Synchronize appropriately before reading a completion time.',
  ),
  'flutter': PracticeSpec(
    'Build a reading counter',
    'Write and render a small app with a button and a changing value.',
    [
      'Create the app widget and state.',
      'Update state from a button callback.',
      'Run it in DartPad or a connected Flutter runner and inspect two viewport sizes.',
    ],
    [
      'The button updates the displayed value.',
      'The layout fits a narrow viewport.',
      'I explained which state triggers a rebuild.',
    ],
    'Keep the count in state rather than a temporary local variable in build.',
  ),
  'oop': PracticeSpec(
    'One interface, two implementations',
    'Create a motor interface with simulated and logging implementations.',
    [
      'Define a small shared interface.',
      'Implement two different behaviors.',
      'Use both through the same caller.',
    ],
    [
      'Both implementations satisfy one contract.',
      'The caller does not depend on their internal fields.',
      'I explained why composition or inheritance fits here.',
    ],
    'Start with one operation such as setCommand.',
  ),
  'python': PracticeSpec(
    'A reliable average',
    'Write a function that processes readings and handles invalid input.',
    [
      'Implement average(values).',
      'Test [2, 4, 6] and an empty list.',
      'Explain the chosen error behavior.',
    ],
    [
      'The normal result is 4.',
      'Empty input has deliberate behavior.',
      'I recorded the tests and results.',
    ],
    'Check for an empty collection before dividing by its length.',
  ),
  'ros2': PracticeSpec(
    'Talk across two machines',
    'Run a publisher in VM A and a subscriber in VM B.',
    [
      'Configure both machines on the lab network with matching ROS domain IDs.',
      'Start a String publisher in VM A and a subscriber in VM B.',
      'Inspect topics and record messages arriving across machines.',
    ],
    [
      'I recorded both hostnames and domain IDs.',
      'VM B received a message from VM A.',
      'I explained what happened when communication was interrupted.',
    ],
    'Matching domain IDs alone is insufficient; network discovery and QoS must also be compatible.',
  ),
  'distributed-systems': PracticeSpec(
    'Retry without duplication',
    'Build a request handler that recognizes repeated operation IDs.',
    [
      'Use separate client and server machine workspaces.',
      'Send the same logical operation twice.',
      'Record one effect and explain the behavior after a timeout.',
    ],
    [
      'I used a stable operation ID.',
      'A retry did not apply the effect twice.',
      'I distinguished a timeout from a known failure.',
    ],
    'Persist the outcome with the operation identity in a real service.',
  ),
  'linux': PracticeSpec(
    'Follow a stream',
    'Use a terminal to inspect files and connect two commands.',
    [
      'Record the working directory and create a notes file.',
      'Use a pipe to count its lines.',
      'Inspect the file permissions and explain them.',
    ],
    [
      'I recorded the path used.',
      'I recorded the pipeline and result.',
      'I explained the permission bits.',
    ],
    'A pipe passes stdout to stdin; stderr is separate by default.',
  ),
  'git': PracticeSpec(
    'A focused commit',
    'Create and inspect a commit containing one logical change.',
    [
      'Inspect the working tree before editing.',
      'Stage one change and review the staged diff.',
      'Commit it and inspect the resulting history.',
    ],
    [
      'I distinguished staged and unstaged changes.',
      'I reviewed the staged diff.',
      'I explained what the commit contains.',
    ],
    'git diff and git diff --staged inspect different comparisons.',
  ),
  'docker': PracticeSpec(
    'Keep data across replacement',
    'Run an app with persistent data outside its container writable layer.',
    [
      'Choose a container image and a persistent volume.',
      'Write a small record and replace the container.',
      'Read the record back from the new instance.',
    ],
    [
      'I recorded the image identity.',
      'The record survived replacement.',
      'I explained the volume lifecycle.',
    ],
    'Treat the image, container, and volume as separate objects.',
  ),
};

Map<String, String> starterFiles(String id) {
  final kind = labKindFor(id);
  return switch (kind) {
    LabKind.robotics => {
      'controller.py': '# Controller draft; execution adapter is not connected.\n# Define your intended observation and command contract.\ndef control(observation, dt):\n    # TODO: calculate a command from the observation\n    return {"linear": 0.0, "angular": 0.0}\n',
      'README.md': '# Robot experiment\n\nRobot model:\nSensors:\nTarget behavior:\nObserved results:\n',
    },
    LabKind.ros => {
      'talker.py': '# VM A: implement a ROS 2 String publisher using rclpy.\n# Topic: /learnable/chatter\n# TODO: create node, publisher, timer, and spin lifecycle.\n',
      'listener.py': '# VM B: implement a ROS 2 String subscriber using rclpy.\n# Topic: /learnable/chatter\n# TODO: log each received message.\n',
      'network.yaml': 'machines:\n  - name: vm-a\n    ros_domain_id: 7\n  - name: vm-b\n    ros_domain_id: 7\nnetwork: private-lab\n',
    },
    LabKind.flutter => {
      'main.dart': "import 'package:flutter/material.dart';\n\nvoid main() => runApp(const MaterialApp(home: Scaffold(\n  body: Center(child: Text('My first lab app')),\n)));\n\n// TODO: add state and a button that updates a counter.\n",
    },
    LabKind.hardware => {
      'sequence.gpio': defaultGpioScript,
      'sketch.ino': '// C++ firmware draft; MCU compiler/emulator is not connected.\n// Use sequence.gpio for runnable local GPIO experiments.\nvoid setup() {\n  // TODO: configure the pins\n}\n\nvoid loop() {\n  // TODO: read inputs and update outputs\n}\n',
    },
    LabKind.computer => {
      'session.sh': '# Command notebook. Commands are not executed by this frontend.\n# Record commands for your connected computer lab here.\npwd\nls\n',
      'notes.md': '# Evidence\n\nMachine A:\nMachine B:\nCommands:\nObserved output:\nExplanation:\n',
    },
    LabKind.programming =>
      id == 'c-cpp' || id == 'gpu-pipeline'
          ? {
              'main.cpp': '#include <iostream>\n\nint main() {\n    // TODO: implement the lesson practice\n    std::cout << "Ready to experiment\\n";\n}\n',
            }
          : {
              'main.py': '# Implement the lesson practice here.\n\ndef main():\n    # TODO: build and test your solution\n    pass\n\nif __name__ == "__main__":\n    main()\n',
            },
  };
}

class LabDraft {
  LabDraft({
    required this.files,
    Set<String>? hardware,
    this.board = 'Arduino Uno',
    this.evidence = '',
    Set<int>? checks,
    this.reviewed = false,
    this.plotCsv = '',
    Map<String, dynamic>? robotConfiguration,
    Map<String, dynamic>? circuit,
  }) : hardware = hardware ?? {},
       circuit = circuit ?? {},
       robotConfiguration = robotConfiguration ?? {},
       checks = checks ?? {};
  final Map<String, String> files;
  final Set<String> hardware;
  String board, evidence;
  final Set<int> checks;
  bool reviewed;
  String plotCsv;
  final Map<String, dynamic> robotConfiguration;
  Map<String, dynamic> circuit;
  Map<String, dynamic> toJson() => {
    'files': files,
    'hardware': hardware.toList(),
    'board': board,
    'evidence': evidence,
    'checks': checks.toList(),
    'reviewed': reviewed,
    'plotCsv': plotCsv,
    'robotConfiguration': robotConfiguration,
    'circuit': circuit,
  };
  factory LabDraft.fromJson(Map<String, dynamic> value) => LabDraft(
    files: Map<String, String>.from(value['files'] as Map),
    hardware: Set<String>.from(value['hardware'] as List? ?? []),
    board: value['board'] as String? ?? 'Arduino Uno',
    evidence: value['evidence'] as String? ?? '',
    checks: Set<int>.from(value['checks'] as List? ?? []),
    reviewed: value['reviewed'] == true,
    plotCsv: value['plotCsv'] as String? ?? '',
    robotConfiguration: Map<String, dynamic>.from(
      value['robotConfiguration'] as Map? ?? {},
    ),
    circuit: Map<String, dynamic>.from(value['circuit'] as Map? ?? {}),
  );
}
