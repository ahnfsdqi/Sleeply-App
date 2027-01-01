import 'dart:async';

import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';

/// Platform just_audio palsu untuk menguji [SleepAudioService] tanpa plugin
/// native. Semua perintah (load/play/seek/loop/volume) direkam agar dapat
/// dibuktikan oleh tes.
class FakeJustAudioPlatform extends JustAudioPlatform {
  final List<FakeAudioPlayerPlatform> players = [];
  int disposePlayerCalls = 0;
  int disposeAllPlayersCalls = 0;

  FakeAudioPlayerPlatform? get lastPlayer =>
      players.isEmpty ? null : players.last;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    final player = FakeAudioPlayerPlatform(request.id);
    players.add(player);
    return player;
  }

  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async {
    disposePlayerCalls++;
    for (final player in players) {
      if (player.id == request.id) {
        await player.dispose(DisposeRequest());
      }
    }
    return DisposePlayerResponse();
  }

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
    DisposeAllPlayersRequest request,
  ) async {
    disposeAllPlayersCalls++;
    return DisposeAllPlayersResponse();
  }

  void reset() {
    players.clear();
    disposePlayerCalls = 0;
    disposeAllPlayersCalls = 0;
  }
}

class FakeAudioPlayerPlatform extends AudioPlayerPlatform {
  FakeAudioPlayerPlatform(super.id);

  final StreamController<PlaybackEventMessage> _playbackEvents =
      StreamController<PlaybackEventMessage>.broadcast();

  String? loadedUri;
  LoopModeMessage loopMode = LoopModeMessage.off;
  final List<LoopModeMessage> loopModeHistory = [];
  final List<double> volumeHistory = [];
  final List<Duration?> seekHistory = [];
  int loadCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int disposeCalls = 0;
  bool playing = false;
  bool disposed = false;

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream =>
      _playbackEvents.stream;

  @override
  Stream<PlayerDataMessage> get playerDataMessageStream =>
      const Stream<PlayerDataMessage>.empty();

  PlaybackEventMessage _event(
    ProcessingStateMessage state, {
    Duration position = Duration.zero,
    Duration? duration = const Duration(seconds: 5),
  }) {
    return PlaybackEventMessage(
      processingState: state,
      updateTime: DateTime.now(),
      updatePosition: position,
      bufferedPosition: duration ?? position,
      duration: duration,
      icyMetadata: null,
      currentIndex: 0,
      androidAudioSessionId: null,
    );
  }

  void emitCompleted() {
    _playbackEvents.add(
      _event(
        ProcessingStateMessage.completed,
        position: const Duration(seconds: 5),
      ),
    );
  }

  void emitState(ProcessingStateMessage state) {
    _playbackEvents.add(_event(state));
  }

  String? _extractUri(AudioSourceMessage source) {
    if (source is UriAudioSourceMessage) return source.uri;
    if (source is ConcatenatingAudioSourceMessage) {
      for (final child in source.children) {
        final uri = _extractUri(child);
        if (uri != null) return uri;
      }
    }
    if (source is ClippingAudioSourceMessage) {
      return _extractUri(source.child);
    }
    return null;
  }

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    loadCalls++;
    loadedUri = _extractUri(request.audioSourceMessage);
    // Beri tahu just_audio bahwa sumber siap diputar.
    _playbackEvents.add(_event(ProcessingStateMessage.ready));
    return LoadResponse(duration: const Duration(seconds: 5));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    playCalls++;
    playing = true;
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    pauseCalls++;
    playing = false;
    return PauseResponse();
  }

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async {
    volumeHistory.add(request.volume);
    return SetVolumeResponse();
  }

  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async {
    return SetSpeedResponse();
  }

  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async {
    return SetPitchResponse();
  }

  @override
  Future<SetSkipSilenceResponse> setSkipSilence(
    SetSkipSilenceRequest request,
  ) async {
    return SetSkipSilenceResponse();
  }

  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async {
    loopMode = request.loopMode;
    loopModeHistory.add(request.loopMode);
    return SetLoopModeResponse();
  }

  @override
  Future<SetShuffleModeResponse> setShuffleMode(
    SetShuffleModeRequest request,
  ) async {
    return SetShuffleModeResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    seekHistory.add(request.position);
    return SeekResponse();
  }

  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async {
    disposeCalls++;
    disposed = true;
    playing = false;
    return DisposeResponse();
  }
}
