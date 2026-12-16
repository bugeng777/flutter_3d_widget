// Run from tool/lab/ with flutter run -t lib/example.dart.
// Copy harbor.glb, marbles.glb and alpine.glb from tool/lab/assets/ into
// your project's assets/ directory and declare them in pubspec.yaml.
import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

void main() => runApp(
  const MaterialApp(debugShowCheckedModeBanner: false, home: PocketWorlds()),
);

class PocketWorlds extends StatefulWidget {
  const PocketWorlds({super.key});

  @override
  State<PocketWorlds> createState() => _PocketWorldsState();
}

class _PocketWorldsState extends State<PocketWorlds> {
  static const worlds = [
    ('harbor', 'Tide', 'Beacon Bay'),
    ('marbles', 'Pinwheel', 'Pinwheel Run'),
    ('alpine', 'Summit', 'Snowline'),
  ];
  int selected = 0;
  String message = 'Drag the model or scroll through the gaps';

  @override
  Widget build(BuildContext context) {
    final (name, clip, title) = worlds[selected];
    return Scaffold(
      backgroundColor: const Color(0xffffefd9),
      appBar: AppBar(title: Text(title)),
      body: Stack(
        children: [
          // The list is behind the entire model viewport.
          ListView.builder(
            itemCount: 24,
            itemBuilder: (context, index) => ListTile(
              title: Text('Row ${index + 1}'),
              onTap: () => setState(
                () => message = 'List received tap on row ${index + 1}',
              ),
            ),
          ),
          Center(
            child: SpatialModel.asset(
              'assets/$name.glb',
              key: ValueKey(name),
              size: 400,
              hitMode: SpatialHitMode.mesh,
              maxFps: 30,
              shadowEnabled: false,
              scene: SpatialScene(
                id: name,
                animation: 'clip:$clip',
                yaw: -12,
                pitch: 24,
                zoom: .82,
              ),
              onTap: (hit) => setState(
                () => message = 'Model received tap on ${hit?.node}',
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            NavigationBar(
              selectedIndex: selected,
              onDestinationSelected: (index) => setState(() {
                selected = index;
                message = 'Drag the model or scroll through the gaps';
              }),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.sailing),
                  label: 'Harbor',
                ),
                NavigationDestination(icon: Icon(Icons.toys), label: 'Marbles'),
                NavigationDestination(
                  icon: Icon(Icons.landscape),
                  label: 'Alpine',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
