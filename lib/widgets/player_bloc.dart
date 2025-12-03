// lib/widgets/player_bloc.dart

import 'dart:async';

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../model/audio_item.dart';

/// ---------- STATE ----------

class PlayerStateX extends Equatable {
  final List<AudioItem> list;
  final int index;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final double volume; // 0..1
  final double rate;   // 0.5..2.0

  const PlayerStateX({
    this.list = const [],
    this.index = 0,
    this.isPlaying = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 1.0,
    this.rate = 1.0,
  });

  double get progress => duration.inMilliseconds == 0
      ? 0
      : (position.inMilliseconds / duration.inMilliseconds).clamp(0, 1);

  AudioItem? get current => list.isEmpty ? null : list[index];

  PlayerStateX copyWith({
    List<AudioItem>? list,
    int? index,
    bool? isPlaying,
    Duration? position,
    Duration? duration,
    double? volume,
    double? rate,
  }) {
    return PlayerStateX(
      list: list ?? this.list,
      index: index ?? this.index,
      isPlaying: isPlaying ?? this.isPlaying,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      volume: volume ?? this.volume,
      rate: rate ?? this.rate,
    );
  }

  @override
  List<Object?> get props =>
      [list, index, isPlaying, position, duration, volume, rate];
}

/// ---------- EVENTS PÚBLICOS ----------

abstract class PlayerEvent extends Equatable {
  const PlayerEvent();
  @override
  List<Object?> get props => [];
}

class PlayerLoadRequested extends PlayerEvent {
  final List<AudioItem> items;
  final int startIndex;

  const PlayerLoadRequested(this.items, {this.startIndex = 0});

  @override
  List<Object?> get props => [items, startIndex];
}

class PlayerIndexSet extends PlayerEvent {
  final int index;
  const PlayerIndexSet(this.index);

  @override
  List<Object?> get props => [index];
}

class PlayerToggleRequested extends PlayerEvent {
  const PlayerToggleRequested();
}

class PlayerNextRequested extends PlayerEvent {
  const PlayerNextRequested();
}

class PlayerPrevRequested extends PlayerEvent {
  const PlayerPrevRequested();
}

class PlayerSeekRequested extends PlayerEvent {
  final Duration position;
  const PlayerSeekRequested(this.position);

  @override
  List<Object?> get props => [position];
}

class PlayerVolumeSet extends PlayerEvent {
  final double volume;
  const PlayerVolumeSet(this.volume);

  @override
  List<Object?> get props => [volume];
}

class PlayerRateSet extends PlayerEvent {
  final double rate;
  const PlayerRateSet(this.rate);

  @override
  List<Object?> get props => [rate];
}

/// ---------- EVENTS INTERNOS (streams de AudioPlayer) ----------

class PlayerPositionChanged extends PlayerEvent {
  final Duration position;
  const PlayerPositionChanged(this.position);

  @override
  List<Object?> get props => [position];
}

class PlayerDurationChanged extends PlayerEvent {
  final Duration duration;
  const PlayerDurationChanged(this.duration);

  @override
  List<Object?> get props => [duration];
}

class PlayerStatusChanged extends PlayerEvent {
  final bool isPlaying;
  const PlayerStatusChanged(this.isPlaying);

  @override
  List<Object?> get props => [isPlaying];
}

/// ---------- BLOC ----------

class PlayerBloc extends Bloc<PlayerEvent, PlayerStateX> {
  final ap.AudioPlayer _player = ap.AudioPlayer();
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<ap.PlayerState>? _stSub;

  bool _initialized = false;

  PlayerBloc() : super(const PlayerStateX()) {
     _posSub = _player.onPositionChanged
        .listen((d) => add(PlayerPositionChanged(d)));

    _durSub = _player.onDurationChanged
        .listen((d) => add(PlayerDurationChanged(d)));

    _stSub = _player.onPlayerStateChanged.listen(
          (s) => add(PlayerStatusChanged(s == ap.PlayerState.playing)),
    );

    // Eventos públicos
    on<PlayerLoadRequested>(_onLoadRequested);
    on<PlayerIndexSet>(_onIndexSet);
    on<PlayerToggleRequested>(_onToggleRequested);
    on<PlayerNextRequested>(_onNextRequested);
    on<PlayerPrevRequested>(_onPrevRequested);
    on<PlayerSeekRequested>(_onSeekRequested);
    on<PlayerVolumeSet>(_onVolumeSet);
    on<PlayerRateSet>(_onRateSet);

    // Eventos internos
    on<PlayerPositionChanged>(_onPositionChanged);
    on<PlayerDurationChanged>(_onDurationChanged);
    on<PlayerStatusChanged>(_onStatusChanged);
  }

  // --------- Métodos públicos que usa tu UI (solo hacen add) ---------

  void load(List<AudioItem> items, {int start = 0}) =>
      add(PlayerLoadRequested(items, startIndex: start));

  void setIndex(int i) => add(PlayerIndexSet(i));

  void toggle() => add(const PlayerToggleRequested());

  void next() => add(const PlayerNextRequested());

  void prev() => add(const PlayerPrevRequested());

  void seek(Duration d) => add(PlayerSeekRequested(d));

  void setVolume(double v) => add(PlayerVolumeSet(v));

  void setRate(double r) => add(PlayerRateSet(r));

  // --------- Handlers de eventos públicos ---------

  Future<void> _onLoadRequested(
      PlayerLoadRequested event,
      Emitter<PlayerStateX> emit,
      ) async {
    if (_initialized) return;
    _initialized = true;

    final items = event.items;
    if (items.isEmpty) {
      emit(state.copyWith(list: items));
      return;
    }

    emit(
      state.copyWith(
        list: items,
        index: event.startIndex,
        position: Duration.zero,
        duration: Duration.zero,
      ),
    );

    await _player.setSourceAsset(items[event.startIndex].assetPath);
    await _player.setVolume(state.volume);
    await _player.setPlaybackRate(state.rate);
  }

  Future<void> _onIndexSet(
      PlayerIndexSet event,
      Emitter<PlayerStateX> emit,
      ) async {
    if (state.list.isEmpty) return;
    await _playIndex(event.index, emit, autoPlay: true);
  }

  Future<void> _onToggleRequested(
      PlayerToggleRequested event,
      Emitter<PlayerStateX> emit,
      ) async {
    if (state.list.isEmpty) return;

    if (state.position >= state.duration &&
        state.duration != Duration.zero &&
        !state.isPlaying) {
      await _player.seek(Duration.zero);
    }

    if (state.isPlaying) {
      await _player.pause();
      emit(state.copyWith(isPlaying: false));
    } else {
      await _player.resume();
      emit(state.copyWith(isPlaying: true));
    }
  }

  Future<void> _onNextRequested(
      PlayerNextRequested event,
      Emitter<PlayerStateX> emit,
      ) async {
    if (state.list.isEmpty) return;
    final len = state.list.length;

    final int newIndex;
    if (state.index == len - 1) {
      // si estamos en la ultima se vamos a la primera
      newIndex = 0;
    } else {
      newIndex = state.index + 1;
    }

    await _playIndex(newIndex, emit, autoPlay: true);
  }

  Future<void> _onPrevRequested(
      PlayerPrevRequested event,
      Emitter<PlayerStateX> emit,
      ) async {
    if (state.list.isEmpty) return;
    final len = state.list.length;

    final int newIndex;
    if (state.index == 0) {
      // si estamos en la primera vamos a la última
      newIndex = len - 1;
    } else {
      newIndex = state.index - 1;
    }

    await _playIndex(newIndex, emit, autoPlay: true);
  }

  Future<void> _onSeekRequested(
      PlayerSeekRequested event,
      Emitter<PlayerStateX> emit,
      ) async {
    await _player.seek(event.position);
    emit(state.copyWith(position: event.position));
  }

  Future<void> _onVolumeSet(
      PlayerVolumeSet event,
      Emitter<PlayerStateX> emit,
      ) async {
    await _player.setVolume(event.volume);
    emit(state.copyWith(volume: event.volume));
  }

  Future<void> _onRateSet(
      PlayerRateSet event,
      Emitter<PlayerStateX> emit,
      ) async {
    await _player.setPlaybackRate(event.rate);
    emit(state.copyWith(rate: event.rate));
  }

  // --------- Handlers de eventos internos ---------

  void _onPositionChanged(
      PlayerPositionChanged event,
      Emitter<PlayerStateX> emit,
      ) {
    emit(state.copyWith(position: event.position));
  }

  void _onDurationChanged(
      PlayerDurationChanged event,
      Emitter<PlayerStateX> emit,
      ) {
    emit(state.copyWith(duration: event.duration));
  }

  void _onStatusChanged(
      PlayerStatusChanged event,
      Emitter<PlayerStateX> emit,
      ) {
    emit(state.copyWith(isPlaying: event.isPlaying));
  }

  // --------- Helper privado ---------

  Future<void> _playIndex(
      int idx,
      Emitter<PlayerStateX> emit, {
        bool autoPlay = true,
      }) async {
    if (state.list.isEmpty) return;

    final clamped = idx.clamp(0, state.list.length - 1);

    await _player.stop();
    await _player.setSourceAsset(state.list[clamped].assetPath);
    await _player.setVolume(state.volume);
    await _player.setPlaybackRate(state.rate);

     await _player.seek(Duration.zero);

    if (autoPlay) {
      await _player.resume();
    }

    emit(
      state.copyWith(
        index: clamped,
        position: Duration.zero,
         isPlaying: autoPlay,
      ),
    );
  }

  @override
  Future<void> close() {
    _posSub?.cancel();
    _durSub?.cancel();
    _stSub?.cancel();
    _player.dispose();
    return super.close();
  }
}
