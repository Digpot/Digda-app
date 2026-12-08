import 'package:digda/features/video/models/video_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('확장자로 업로드 형식을 정한다', () {
    expect(videoContentTypeOf('/a/IMG_1.MOV'), 'video/quicktime');
    expect(videoContentTypeOf('/a/clip.mp4'), 'video/mp4');
    expect(videoContentTypeOf('/a/clip.avi'), isNull);
  });

  test('서버 응답을 읽는다', () {
    final vault = VideoVault.fromJson({
      'quota': {'used': 2, 'limit': 2, 'mochiLevel': 7, 'maxSizeBytes': 524288000, 'month': '2026-12', 'nextLevel': 10, 'nextLimit': 3},
      'videos': [
        {
          'videoId': 1,
          'title': '',
          'sizeBytes': 412090368,
          'createdAt': '2026-12-07T22:00:00.123456',
          'uploadMonth': '2026-12',
          'uploaderId': 'u',
          'uploaderName': null,
          'mine': true,
          'deletable': true,
        }
      ],
    });
    expect(vault.quota.isFull, isTrue);
    expect(vault.quota.maxSizeMb, 500);
    expect(vault.videos.single.sizeBytes, 412090368);
  });
}
