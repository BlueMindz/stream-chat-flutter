import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rxdart/rxdart.dart';
import 'package:stream_chat_flutter/src/audio/audio_playlist_controller.dart';
import 'package:stream_chat_flutter/src/audio/audio_playlist_state.dart';
import 'package:stream_chat_flutter/src/audio/stream_playback_speed_toggle.dart';

class MockAudioPlayer extends Mock implements AudioPlayer {}

class FakeAudioSource extends Fake implements AudioSource {}

void main() {
  group('StreamAudioPlaylistController', () {
    late MockAudioPlayer mockPlayer;
    late StreamAudioPlaylistController controller;
    late PublishSubject<PlayerState> stateController;
    late PublishSubject<Duration> positionController;
    late PublishSubject<double> speedController;

    final fakeTrack1 = PlaylistTrack(
      title: 'test1.m4a',
      uri: Uri.file('voice_recordings/test1.m4a'),
      waveform: List.filled(50, 0.5),
      duration: const Duration(seconds: 300),
    );

    final fakeTrack2 = PlaylistTrack(
      title: 'test2.m4a',
      uri: Uri.file('voice_recordings/test2.m4a'),
      waveform: List.filled(50, 0.5),
      duration: const Duration(seconds: 900),
    );

    Future<Duration?> _setAudioSource() {
      return mockPlayer.setAudioSource(
        any(),
        initialPosition: any(named: 'initialPosition'),
      );
    }

    setUpAll(() {
      registerFallbackValue(Duration.zero);
      registerFallbackValue(FakeAudioSource());
    });

    setUp(() {
      mockPlayer = MockAudioPlayer();
      when(() => mockPlayer.dispose()).thenAnswer((_) async {});

      stateController = PublishSubject<PlayerState>();
      positionController = PublishSubject<Duration>();
      speedController = PublishSubject<double>();

      // Default mock behaviors
      when(() => mockPlayer.playerStateStream).thenAnswer((_) => stateController.stream);
      when(() => mockPlayer.positionStream).thenAnswer((_) => positionController.stream);
      when(() => mockPlayer.speedStream).thenAnswer((_) => speedController.stream);

      controller = StreamAudioPlaylistController.raw(
        player: mockPlayer,
        state: AudioPlaylistState(tracks: [fakeTrack1, fakeTrack2]),
      )..initialize();
    });

    tearDown(() {
      stateController.close();
      positionController.close();
      speedController.close();
      controller.dispose();
    });

    test('controller initializes with correct default state', () {
      expect(controller.value.tracks.length, equals(2));
      expect(controller.value.currentIndex, isNull);
      expect(controller.value.speed, equals(StreamPlaybackSpeed.x1));
      expect(controller.value.loopMode, equals(PlaylistLoopMode.off));
    });

    group('Track Navigation', () {
      test('skipToItem selects correct track', () async {
        when(_setAudioSource).thenAnswer((_) async => null);
        when(() => mockPlayer.play()).thenAnswer((_) async {});

        await controller.skipToItem(1);

        expect(controller.value.currentIndex, equals(1));
        verify(_setAudioSource).called(1);
        verify(() => mockPlayer.play()).called(1);
      });

      test('skipToItem leaves no track selected when the load fails', () async {
        when(_setAudioSource).thenThrow(PlayerException(-11829, 'Cannot Open', null));

        await expectLater(controller.skipToItem(1), throwsA(isA<PlayerException>()));

        expect(controller.value.currentIndex, isNull);
        expect(controller.value.tracks[1].state, TrackState.idle);
        verifyNever(() => mockPlayer.play());
      });

      test('skipToNext cycles through tracks', () async {
        when(_setAudioSource).thenAnswer((_) async => null);
        when(() => mockPlayer.play()).thenAnswer((_) async {});

        await controller.skipToItem(0);
        await controller.skipToNext();

        expect(controller.value.currentIndex, equals(1));
        verify(_setAudioSource).called(2);
        verify(() => mockPlayer.play()).called(2);
      });

      test('skipToPrevious cycles through tracks', () async {
        when(_setAudioSource).thenAnswer((_) async => null);
        when(() => mockPlayer.play()).thenAnswer((_) async {});

        await controller.skipToItem(1);
        await controller.skipToPrevious();

        expect(controller.value.currentIndex, equals(0));
        verify(_setAudioSource).called(2);
        verify(() => mockPlayer.play()).called(2);
      });
    });

    group('Playlist Management', () {
      test('updatePlaylist replaces tracks', () async {
        when(() => mockPlayer.stop()).thenAnswer((_) async {});

        final newTracks = [
          PlaylistTrack(
            title: 'new-track.mp3',
            uri: Uri.parse('https://example.com/new-track.mp3'),
          ),
        ];

        await controller.updatePlaylist(newTracks);

        expect(controller.value.currentIndex, isNull);
        expect(controller.value.tracks, equals(newTracks));
        verify(() => mockPlayer.stop()).called(1);
      });

      test('setLoopMode updates playlist loop configuration', () async {
        await controller.setLoopMode(PlaylistLoopMode.all);
        expect(controller.value.loopMode, equals(PlaylistLoopMode.all));

        await controller.setLoopMode(PlaylistLoopMode.one);
        expect(controller.value.loopMode, equals(PlaylistLoopMode.one));

        await controller.setLoopMode(PlaylistLoopMode.off);
        expect(controller.value.loopMode, equals(PlaylistLoopMode.off));
      });
    });

    group('Playback Control', () {
      test('play invokes audio player', () async {
        when(() => mockPlayer.play()).thenAnswer((_) async {});

        await controller.play();

        verify(() => mockPlayer.play()).called(1);
      });

      test('pause stops playback', () async {
        when(() => mockPlayer.pause()).thenAnswer((_) async {});

        await controller.pause();

        verify(() => mockPlayer.pause()).called(1);
      });

      test('setSpeed changes playback rate', () async {
        when(() => mockPlayer.setSpeed(any())).thenAnswer((_) async {});
        // The chosen speed outlives the controller, so put it back.
        addTearDown(() => controller.setSpeed(StreamPlaybackSpeed.x1));

        const playbackSpeed = StreamPlaybackSpeed.x2;
        await controller.setSpeed(playbackSpeed);

        verify(() => mockPlayer.setSpeed(playbackSpeed.speed)).called(1);
      });
    });

    group('Stream Interactions', () {
      setUp(() {
        when(_setAudioSource).thenAnswer((_) async => null);
        when(() => mockPlayer.play()).thenAnswer((_) async {});
        when(() => mockPlayer.pause()).thenAnswer((_) async {});
        when(() => mockPlayer.seek(any())).thenAnswer((_) async {});
      });

      test('playerStateStream updates track state', () async {
        await controller.skipToItem(0);

        // Simulate track idle
        stateController.add(PlayerState(false, ProcessingState.idle));
        await Future.delayed(Duration.zero);
        expect(controller.value.tracks[0].state, equals(TrackState.idle));

        // Simulate track loading
        stateController.add(PlayerState(false, ProcessingState.loading));
        await Future.delayed(Duration.zero);
        expect(controller.value.tracks[0].state, equals(TrackState.loading));

        // Simulate track paused
        stateController.add(PlayerState(false, ProcessingState.ready));
        await Future.delayed(Duration.zero);
        expect(controller.value.tracks[0].state, equals(TrackState.paused));

        // Simulate track playing
        stateController.add(PlayerState(true, ProcessingState.ready));
        await Future.delayed(Duration.zero);
        expect(controller.value.tracks[0].state, equals(TrackState.playing));
      });

      test('positionStream updates track position', () async {
        await controller.skipToItem(0);

        const testPosition = Duration(seconds: 30);
        positionController.add(testPosition);
        await Future.delayed(Duration.zero);

        expect(controller.value.tracks[0].position, equals(testPosition));
      });

      test('speedStream updates playback speed', () async {
        speedController.add(2);
        await Future.delayed(Duration.zero);
        expect(controller.value.speed, equals(StreamPlaybackSpeed.x2));

        speedController.add(1.5);
        await Future.delayed(Duration.zero);
        expect(controller.value.speed, equals(StreamPlaybackSpeed.x1_5));

        speedController.add(0.5);
        await Future.delayed(Duration.zero);
        expect(controller.value.speed, equals(StreamPlaybackSpeed.x0_5));

        speedController.add(1);
        await Future.delayed(Duration.zero);
        expect(controller.value.speed, equals(StreamPlaybackSpeed.x1));
      });

      test('track completes and auto-advances', () async {
        await controller.skipToItem(0);

        // Simulate track completion
        stateController.add(PlayerState(true, ProcessingState.completed));
        await Future.delayed(Duration.zero);

        // Verify auto-advance occurs
        expect(controller.value.currentIndex, equals(1));
      });
    });

    group('Multiple playlists', () {
      late MockAudioPlayer otherPlayer;
      late StreamAudioPlaylistController other;

      setUp(() {
        otherPlayer = MockAudioPlayer();
        when(() => otherPlayer.playerStateStream).thenAnswer((_) => const Stream.empty());
        when(() => otherPlayer.positionStream).thenAnswer((_) => const Stream.empty());
        when(() => otherPlayer.speedStream).thenAnswer((_) => const Stream.empty());
        when(() => otherPlayer.dispose()).thenAnswer((_) async {});

        for (final player in [mockPlayer, otherPlayer]) {
          when(player.play).thenAnswer((_) async {});
          when(player.pause).thenAnswer((_) async {});
          when(() => player.setSpeed(any())).thenAnswer((_) async {});
          when(
            () => player.setAudioSource(any(), initialPosition: any(named: 'initialPosition')),
          ).thenAnswer((_) async => null);
        }

        other = StreamAudioPlaylistController.raw(
          player: otherPlayer,
          state: AudioPlaylistState(tracks: [fakeTrack1]),
        )..initialize();
      });

      test('starting one pauses the one that is playing', () async {
        addTearDown(other.dispose);

        await controller.skipToItem(0);
        verifyNever(() => mockPlayer.pause());

        await other.skipToItem(0);
        verify(() => mockPlayer.pause()).called(1);
        verify(() => otherPlayer.play()).called(1);
      });

      test('resuming one pauses the one that is playing', () async {
        addTearDown(other.dispose);

        await controller.skipToItem(0);
        await other.skipToItem(0);
        await controller.play();

        verify(() => otherPlayer.pause()).called(1);
        verify(() => mockPlayer.play()).called(2);
      });

      test('one still loading does not play once another is started', () async {
        addTearDown(other.dispose);

        final load = Completer<Duration?>();
        when(_setAudioSource).thenAnswer((_) => load.future);

        final slowStart = controller.skipToItem(0);
        await other.skipToItem(0);
        load.complete(null);
        await slowStart;

        verifyNever(() => mockPlayer.play());
        verify(() => otherPlayer.play()).called(1);
        verifyNever(() => otherPlayer.pause());
      });

      test('a speed chosen on one applies to the others', () async {
        addTearDown(other.dispose);
        addTearDown(() => controller.setSpeed(StreamPlaybackSpeed.x1));

        await controller.setSpeed(StreamPlaybackSpeed.x1_5);

        expect(controller.value.speed, StreamPlaybackSpeed.x1_5);
        expect(other.value.speed, StreamPlaybackSpeed.x1_5);
        verify(() => mockPlayer.setSpeed(1.5)).called(1);
        verify(() => otherPlayer.setSpeed(1.5)).called(1);
      });

      test('one created later starts at the chosen speed', () async {
        addTearDown(() => controller.setSpeed(StreamPlaybackSpeed.x1));
        other.dispose();
        await controller.setSpeed(StreamPlaybackSpeed.x1_5);

        final later = StreamAudioPlaylistController.raw(
          player: otherPlayer,
          state: AudioPlaylistState(tracks: [fakeTrack1]),
        )..initialize();
        addTearDown(later.dispose);

        expect(later.value.speed, StreamPlaybackSpeed.x1_5);
        verify(() => otherPlayer.setSpeed(1.5)).called(1);
      });

      test('a speed chosen on one becomes the preferred speed', () async {
        addTearDown(() => controller.setSpeed(StreamPlaybackSpeed.x1));

        await controller.setSpeed(StreamPlaybackSpeed.x1_5);

        expect(StreamPlaybackSpeed.preferred.value, StreamPlaybackSpeed.x1_5);
      });

      test('a restored preferred speed applies to every one', () {
        addTearDown(other.dispose);
        addTearDown(() => StreamPlaybackSpeed.preferred.value = StreamPlaybackSpeed.x1);

        StreamPlaybackSpeed.preferred.value = StreamPlaybackSpeed.x1_5;

        expect(controller.value.speed, StreamPlaybackSpeed.x1_5);
        expect(other.value.speed, StreamPlaybackSpeed.x1_5);
      });

      test('a disposed one does not receive a chosen speed', () async {
        addTearDown(() => controller.setSpeed(StreamPlaybackSpeed.x1));
        other.dispose();

        await controller.setSpeed(StreamPlaybackSpeed.x1_5);

        verifyNever(() => otherPlayer.setSpeed(any()));
      });

      test('a disposed one is not paused', () async {
        await other.skipToItem(0);
        other.dispose();
        await controller.skipToItem(0);

        verifyNever(() => otherPlayer.pause());
        verify(() => mockPlayer.play()).called(1);
      });
    });
  });
}
