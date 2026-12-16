import 'package:flutter/material.dart';
import 'package:flutter_3d_widget/flutter_3d_widget.dart';

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xff007e70)),
    home: const ShadowDemo(),
  ),
);

class ShadowDemo extends StatefulWidget {
  const ShadowDemo({super.key});
  @override
  State<ShadowDemo> createState() => _ShadowDemoState();
}

class _ShadowDemoState extends State<ShadowDemo> {
  bool enabled = true;
  double azimuth = -35;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xfff3f5ef),
    body: SafeArea(
      child: Column(
        children: [
          const SizedBox(height: 16),
          const Text(
            '甲虫松鼠',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 22,
              color: Color(0xff163e38),
            ),
          ),
          Expanded(
            child: Center(
              child: SpatialModel.asset(
                'assets/squirrel.glb',
                size: 520,
                scene: SpatialScene(
                  id: 'squirrel',
                  animation: 'clip:Acorn',
                  yaw: -12,
                  pitch: 18,
                  zoom: .735,
                  lights: SpatialLights(
                    azimuth: azimuth,
                    elevation: 62,
                    power: .7,
                    ambient: .49,
                    fill: .29,
                    shine: .07,
                    rim: .21,
                    shadow: .32,
                  ),
                ),
                maxFps: 30,
                shadowMode: SpatialShadowMode.projected,
                shadowEnabled: enabled,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text(
                      '地面阴影',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: enabled,
                    onChanged: (v) => setState(() => enabled = v),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        const Text('光源方向'),
                        Expanded(
                          child: Slider(
                            min: -45,
                            max: 45,
                            value: azimuth,
                            onChanged: (v) => setState(() => azimuth = v),
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text(
                            '${azimuth.round()}°',
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
