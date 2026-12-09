import 'dart:async';

import 'package:dio/dio.dart';
import 'package:digda/core/di.dart';
import 'package:digda/core/network/api_client.dart';
import 'package:digda/core/network/api_exception.dart';
import 'package:digda/features/group_room/state/active_group_session.dart';
import 'package:digda/features/video/data/video_repository.dart';
import 'package:digda/features/video/models/video_models.dart';
import 'package:digda/screens/video/video_upload_dialog.dart';
import 'package:digda/screens/video/video_vault_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// complete/delete 요청을 기록하고 정해 둔 상태 코드로 실패시킨다. 0 은 네트워크 끊김.
class _Api implements ApiClient {
  _Api({this.completeStatus});

  final int? completeStatus;
  final calls = <String>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final method = invocation.memberName == #post ? 'POST' : 'DELETE';
    final path = invocation.positionalArguments.first as String;
    calls.add('$method $path');
    final status = method == 'POST' ? completeStatus : null;
    if (status == null) return Future.value(Response<void>(requestOptions: RequestOptions()));
    return Future<Response<void>>.error(DioException(
      requestOptions: RequestOptions(),
      error: status == 0 ? null : ApiException(statusCode: status, code: 'X', message: 'x'),
    ));
  }
}

class _Store implements PendingUploadStore {
  String? value = '7:42';

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String? v) async => value = v;
}

class _Vault implements VideoRepository {
  @override
  Future<void> recoverInterrupted() async {}

  @override
  Future<VideoVault> list(String groupRoomId) async => VideoVault(
        quota: const VideoQuota(
            used: 1, limit: 3, mochiLevel: 11, maxSizeBytes: 524288000, month: '2026-12'),
        videos: [_video(2, '12월 영상', '2026-12'), _video(1, '11월 영상', '2026-11')],
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

GroupVideo _video(int id, String title, String month) => GroupVideo(
      id: id,
      title: title,
      sizeBytes: 1048576,
      createdAt: DateTime.parse('$month-05'),
      uploadMonth: month,
      uploaderId: 'u',
      uploaderName: '민수',
      mine: true,
      deletable: true,
    );

void main() {
  group('끊긴 업로드 정리', () {
    Future<(List<String>, String?)> recover(int? status) async {
      final api = _Api(completeStatus: status);
      final store = _Store();
      await VideoRepository(apiClient: api, pendingStore: store).recoverInterrupted();
      return (api.calls, store.value);
    }

    test('파일이 다 올라가 있으면 완료 처리만 한다', () async {
      final (calls, left) = await recover(null);
      expect(calls, ['POST /group-rooms/7/videos/42/complete']);
      expect(left, isNull);
    });

    test('덜 올라갔으면 예약을 지워 한도를 돌려놓는다', () async {
      final (calls, left) = await recover(409);
      expect(calls.last, 'DELETE /group-rooms/7/videos/42');
      expect(left, isNull);
    });

    test('네트워크나 서버 오류면 지우지 않고 다음에 다시 한다', () async {
      for (final status in [0, 503]) {
        final (calls, left) = await recover(status);
        expect(calls, hasLength(1));
        expect(left, '7:42');
      }
    });
  });

  testWidgets('지난달은 보기만 되고 이번 달에만 올릴 수 있다', (tester) async {
    Di.videoRepository = _Vault();
    Di.activeGroup = ActiveGroupSession()
      ..enter(groupRoomId: '7', groupRoomName: '우리', isOwner: true);

    await tester.pumpWidget(MaterialApp(home: VideoVaultScreen(initialMonth: DateTime(2026, 11))));
    await tester.pump();
    expect(find.text('11월 영상'), findsOneWidget);
    expect(find.text('12월 영상'), findsNothing);
    expect(find.text('영상 올리기'), findsNothing);
    expect(find.textContaining('더 올릴 수 없어요'), findsOneWidget);

    await tester.tap(find.byTooltip('다음 달'));
    await tester.pump();
    expect(find.text('12월 영상'), findsOneWidget);
    expect(find.text('영상 올리기'), findsOneWidget);
    expect(find.textContaining('이번 달 1 / 3개'), findsOneWidget);
  });

  testWidgets('업로드 창은 닫히지 않다가 끝나면 결과를 돌려준다', (tester) async {
    final done = Completer<void>();
    VideoUploadResult? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await showVideoUploadDialog(context, upload: (_, onProgress) {
              onProgress(0.4);
              return done.future;
            });
          },
          child: const Text('start'),
        ),
      ),
    ));
    await tester.tap(find.text('start'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('40%'), findsOneWidget);

    await tester.tapAt(const Offset(5, 5));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('40%'), findsOneWidget);

    done.complete();
    await tester.pumpAndSettle();
    expect(find.text('40%'), findsNothing);
    expect(result, isA<VideoUploadDone>());
  });
}
