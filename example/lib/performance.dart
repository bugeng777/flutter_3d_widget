part of 'relay.dart';

// This is an example-app preference. The package never modifies a window.
class _PerformanceBar extends StatefulWidget {
  const _PerformanceBar({
    required this.station,
    required this.night,
    required this.site,
  });
  final GlobalKey<SpatialViewState> station;
  final bool night;
  final _Site site;

  @override
  State<_PerformanceBar> createState() => _PerformanceBarState();
}

class _PerformanceBarState extends State<_PerformanceBar>
    with WidgetsBindingObserver {
  static const _display = MethodChannel('dev.flutterspatial.relay/display');
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  int? _hz, _requestedHz, _models, _frames;
  int _modelCount = 0, _lastReport = 0;
  final _clock = Stopwatch();
  final _rasterTimes = Queue<int>();
  Timer? _timer;
  bool _active = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<List<double?>?> _displayRates() async {
    if (!_android) return null;
    try {
      return await _display.invokeListMethod<double?>('rates');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> _readRate() async {
    final generation = _generation;
    final rates = await _displayRates();
    if (!mounted || !_active || generation != _generation) return;
    final hz = (rates?.first ?? View.of(context).display.refreshRate).round();
    final requested = rates?.last?.round();
    if (hz != _hz || requested != _requestedHz) {
      setState(() {
        _hz = hz;
        _requestedHz = requested;
      });
    }
  }

  // Flutter delivers completed frame timings in batches. Use their original
  // timestamps, not the arrival time, and never run a ticker just for the HUD.
  void _timings(List<ui.FrameTiming> timings) {
    if (!_active || timings.isEmpty) return;
    _lastReport = _clock.elapsedMilliseconds;
    for (final frame in timings) {
      final stamp = frame.timestampInMicroseconds(ui.FramePhase.rasterFinish);
      if (_rasterTimes.isNotEmpty && stamp <= _rasterTimes.last) continue;
      _rasterTimes.add(stamp);
      while (_rasterTimes.first < stamp - 1000000) {
        _rasterTimes.removeFirst();
      }
    }
    if (_rasterTimes.length < 2) return;
    final span = _rasterTimes.last - _rasterTimes.first;
    if (span < 400000) return;
    final fps = ((_rasterTimes.length - 1) * 1000000 / span).round();
    if (fps != _frames) setState(() => _frames = fps);
  }

  void _sample(Timer timer) {
    final count = widget.station.currentState?.projectionCount ?? 0;
    final elapsed = _clock.elapsedMicroseconds;
    if (elapsed <= 0) return;
    final fps = (math.max(0, count - _modelCount) * 1000000 / elapsed).round();
    _modelCount = count;
    _clock.reset();
    _lastReport -= elapsed ~/ 1000;
    final idle = _lastReport < -1600;
    if (idle) _rasterTimes.clear();
    if (fps != _models || (idle && _frames != 0)) {
      setState(() {
        _models = fps;
        if (idle) _frames = 0;
      });
    }
    unawaited(_readRate());
  }

  void _resetCounters() {
    _frames = _models = null;
    _rasterTimes.clear();
    _lastReport = 0;
    _modelCount = widget.station.currentState?.projectionCount ?? 0;
    _clock
      ..reset()
      ..start();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), _sample);
  }

  void _start() {
    if (_active) return;
    _active = true;
    _resetCounters();
    SchedulerBinding.instance.addTimingsCallback(_timings);
    unawaited(_readRate());
  }

  void _stop() {
    if (!_active) return;
    _active = false;
    _generation++;
    _timer?.cancel();
    _clock.stop();
    SchedulerBinding.instance.removeTimingsCallback(_timings);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
    } else {
      _stop();
    }
  }

  @override
  void didUpdateWidget(_PerformanceBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_active) return;
    if (oldWidget.site != widget.site) {
      _resetCounters();
      _modelCount = 0;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.night ? _paper : _ink;
    final dim = widget.night ? _silver : _muted;
    final accent = widget.night ? _iceBlue : _blue;
    return Tooltip(
      message: '屏幕刷新率、画面帧率和模型投影频率',
      child: SizedBox(
        height: 48,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              const Icon(Icons.graphic_eq, size: 21, color: _red),
              const SizedBox(width: 7),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label(
                    (_requestedHz ?? 0) > 0 ? '请求 $_requestedHz Hz' : '屏幕刷新率',
                    12,
                    ink,
                    1,
                  ),
                  _label('${(_hz ?? 0) > 0 ? _hz : "–"} Hz', 11, dim, .4),
                ],
              ),
              Container(
                height: 28,
                width: 1,
                color: dim.withAlpha(90),
                margin: const EdgeInsets.symmetric(horizontal: 10),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('画面 ${_frames ?? "–"} FPS', 12, ink, .4),
                  _label('模型 ${_models ?? "–"} FPS', 12, accent, .4),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
