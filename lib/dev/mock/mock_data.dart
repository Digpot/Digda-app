import 'package:dio/dio.dart';

/// dev 미리보기용 가짜 데이터. 실제 서버 응답 형태(models 의 fromJson)에 맞춘다.
const kMockGroupId = '101';

const _me = {'userId': 'u1', 'id': 'u1', 'name': '승호', 'profileImage': null};
const _mina = {'userId': 'u2', 'id': 'u2', 'name': '미나', 'profileImage': null};
const _jun = {'userId': 'u3', 'id': 'u3', 'name': '준', 'profileImage': null};
const _sora = {'userId': 'u4', 'id': 'u4', 'name': '소라', 'profileImage': null};

String _d(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime get _today {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String _iso(DateTime d) => '${d.toUtc().toIso8601String().split('.').first}Z';

Map<String, dynamic> _schedule(String id, String title, String color, int startOffset,
    {int days = 0, String? time, List<Map<String, dynamic>> who = const [_me, _mina]}) {
  final s = _today.add(Duration(days: startOffset));
  return {
    'id': id,
    'title': title,
    'color': color,
    'startDate': _d(s),
    'endDate': _d(s.add(Duration(days: days))),
    'startTime': time,
    'endTime': time == null ? null : '${(int.parse(time.split(':')[0]) + 2).toString().padLeft(2, '0')}:00',
    'allDay': time == null,
    'participants': who,
    'createdBy': _me,
    'commentCount': 2,
    'createdAt': _iso(_today.subtract(const Duration(days: 3))),
    'expenses': const [],
    'expenseTotal': 0,
  };
}

List<Map<String, dynamic>> get _schedules => [
      // 시즌 중 어두운 붉은색으로 저장된 일정 — 코랄로 보여야 한다.
      _schedule('s1', '제주도 가족여행', '#D63D4E', 2, days: 2),
      _schedule('s2', '크리스마스 파티', '#FF6B6B', 14 - _today.weekday % 7, time: '18:00'),
      _schedule('s3', '엄마 생신', '#A78BFA', 5, time: '12:00'),
      _schedule('s4', '영화 보기', '#60A5FA', 0, time: '19:30', who: const [_me, _jun]),
      _schedule('s5', '헬스장', '#34D399', -2, time: '07:00', who: const [_me]),
      _schedule('s6', '송년회', '#FBBF24', 9, time: '19:00', who: const [_me, _mina, _jun, _sora]),
      // 한 날에 일정 여러 개 — 3개는 다 보이고, 4개부터 "+N".
      _schedule('s7', '브런치', '#60A5FA', -4, time: '10:00'),
      _schedule('s8', '장보기', '#34D399', -4, time: '14:00'),
      _schedule('s9', '케이크 픽업', '#FBBF24', -4, time: '17:00'),
      _schedule('s10', '병원', '#A78BFA', -1, time: '09:00'),
      _schedule('s11', '점심 약속', '#60A5FA', -1, time: '12:00'),
      _schedule('s12', '카페', '#34D399', -1, time: '15:00'),
      _schedule('s13', '저녁 외식', '#FF6B6B', -1, time: '18:00'),
      _schedule('s14', '산책', '#FBBF24', -1, time: '21:00'),
    ];

Map<String, dynamic> _diary(String id, String title, int dayOffset, int mood, Map<String, dynamic> by) => {
      'id': id,
      'title': title,
      'date': _iso(_today.subtract(Duration(days: dayOffset))),
      'weather': 1 + dayOffset % 4,
      'mood': mood,
      'location': '서울 마포구',
      'thumbnailUrl': null,
      'imageCount': 0,
      'createdBy': by,
      'commentCount': dayOffset % 3,
      'likeCount': 3 + dayOffset,
      'likedByMe': dayOffset.isEven,
      'createdAt': _iso(_today.subtract(Duration(days: dayOffset))),
    };

List<Map<String, dynamic>> get _diaries => [
      _diary('d1', '첫눈 온 날 ☃️', 0, 1, _me),
      _diary('d2', '다같이 붕어빵', 1, 2, _mina),
      _diary('d3', '트리 꾸미기', 3, 1, _jun),
      _diary('d4', '퇴근길 야경', 6, 3, _sora),
    ];

Map<String, dynamic> get _vault {
  final month = '${_today.year}-${_today.month.toString().padLeft(2, '0')}';
  Map<String, dynamic> v(int id, String title, int day, Map<String, dynamic> by, bool mine) => {
        'videoId': id,
        'title': title,
        'sizeBytes': 48 * 1024 * 1024 + id * 1000000,
        'createdAt': _iso(_today.subtract(Duration(days: day))),
        'uploadMonth': month,
        'uploaderId': by['userId'],
        'uploaderName': by['name'],
        'mine': mine,
        'deletable': mine,
      };
  return {
    'quota': {
      'used': 2,
      'limit': 5,
      'mochiLevel': 7,
      'maxSizeBytes': 200 * 1024 * 1024,
      'month': month,
      'nextLevel': 10,
      'nextLimit': 8,
    },
    'videos': [
      v(1, '트리 점등식 🎄', 1, _mina, false),
      v(2, '', 4, _me, true),
    ],
  };
}

final List<(String, RegExp, Object? Function(RequestOptions))> mockRoutes = [
  ('GET', RegExp(r'^/users/me$'), (_) => {
        'id': 'u1',
        'name': '승호',
        'email': 'preview@digpot.app',
        'provider': 'kakao',
        'createdAt': _iso(_today.subtract(const Duration(days: 120))),
      }),
  ('GET', RegExp(r'^/users/me/notification-settings$'), (_) => <String, dynamic>{}),
  ('GET', RegExp(r'^/users/me/privacy-settings$'), (_) => <String, dynamic>{}),
  ('GET', RegExp(r'^/app-config$'), (_) => {'noticeEnabled': true, 'noticeMessage': '🎄 메리 크리스마스! 연말 일정 미리 공유해요', 'seasonTheme': Uri.base.queryParameters['season'] ?? 'CHRISTMAS'}),
  ('GET', RegExp(r'^/blocks/users$'), (_) => <dynamic>[]),
  ('GET', RegExp(r'^/notifications$'), (_) => {'notifications': _notis(), 'total': 6, 'unreadCount': 2}),
  ('GET', RegExp(r'^/group-rooms/\d+/highlights$'), (_) => {'highlights': <dynamic>[]}),
  ('GET', RegExp(r'^/group-rooms$'), (_) => {
        'groupRooms': [
          {
            'id': kMockGroupId,
            'name': '우리 가족 여행',
            'memberCount': 4,
            'maxMembers': 10,
            'myRole': 'owner',
            'lastActivityAt': _iso(_today),
          },
          {
            'id': '102',
            'name': '대학 동기 모임',
            'memberCount': 6,
            'maxMembers': 10,
            'myRole': 'member',
            'lastActivityAt': _iso(_today.subtract(const Duration(days: 2))),
          },
        ],
      }),
  ('GET', RegExp(r'^/group-rooms/\d+$'), (_) => {
        'groupRoom': {
          'id': kMockGroupId,
          'name': '우리 가족 여행',
          'maxMembers': 10,
          'memberCount': 4,
          'ownerId': 'u1',
          'createdAt': _iso(_today.subtract(const Duration(days: 90))),
        },
        'memberships': [
          {..._me, 'role': 'owner'},
          {..._mina, 'role': 'member'},
          {..._jun, 'role': 'member'},
          {..._sora, 'role': 'member'},
        ],
        'myRole': 'owner',
        'inviteCode': 'A3X9K2',
      }),
  ('GET', RegExp(r'^/group-rooms/\d+/home$'), (_) => {
        'userName': '승호',
        'today': {'scheduleCount': 1, 'newDiaryCount': 2, 'unreadCount': 3},
        'activeGroup': {
          'id': kMockGroupId,
          'name': '우리 가족 여행',
          'memberCount': 4,
          'myRole': 'owner',
          'members': [
            {..._me, 'role': 'owner'},
            {..._mina, 'role': 'member'},
            {..._jun, 'role': 'member'},
            {..._sora, 'role': 'member'},
          ],
          'nextEvent': {
            'id': 's1',
            'title': '제주도 가족여행',
            'startDate': _d(_today.add(const Duration(days: 2))),
            'allDay': true,
            'color': '#D63D4E',
          },
        },
      }),
  ('GET', RegExp(r'^/group-rooms/\d+/memberships$'), (_) => {
        'memberships': [
          for (final (m, c) in [(_me, '#FF6B6B'), (_mina, '#A78BFA'), (_jun, '#60A5FA'), (_sora, '#34D399')])
            {...m, 'color': c, 'role': m == _me ? 'owner' : 'member', 'joinedAt': _iso(_today.subtract(const Duration(days: 80)))},
        ],
      }),
  ('GET', RegExp(r'^/group-rooms/\d+/schedules$'), (_) => {'schedules': _schedules}),
  ('GET', RegExp(r'^/group-rooms/\d+/schedules/s1$'), (_) => {'schedule': _schedules.first, 'comments': <dynamic>[]}),
  ('GET', RegExp(r'^/group-rooms/\d+/ledger$'), (o) => {
        'year': int.tryParse('${o.queryParameters['year']}') ?? _today.year,
        'month': int.tryParse('${o.queryParameters['month']}') ?? _today.month,
        'totalAmount': 0,
      }),
  ('GET', RegExp(r'^/group-rooms/\d+/diaries/d\d+$'), (_) => {
        'diary': {
          ..._diaries.first,
          'content': '오늘 아침에 일어나 보니 창밖이 온통 하얗게 변해 있었다. 다 같이 공원에 나가서 눈사람을 만들고, 돌아오는 길에 붕어빵을 사 먹었다. 손은 꽁꽁 얼었지만 마음은 따뜻했던 하루!',
          'updatedAt': _iso(_today),
          'imageUrls': <dynamic>[],
        },
        'comments': [
          {'id': 1, 'text': '눈사람 너무 귀엽다 ☃️', 'createdBy': _mina, 'createdAt': _iso(_today)},
          {'id': 2, 'text': '붕어빵 나도 먹고 싶어요', 'createdBy': _jun, 'createdAt': _iso(_today)},
        ],
      }),
  ('GET', RegExp(r'^/group-rooms/\d+/diaries/by-date$'), (_) => {'date': DateTime.now().toUtc().toIso8601String(), 'diaries': _diaries}),
  ('GET', RegExp(r'^/group-rooms/\d+/diaries$'), (_) => {'diaries': _diaries, 'total': _diaries.length}),
  ('GET', RegExp(r'^/group-rooms/\d+/diaries/calendar$'), (_) => {
        'entries': [
          for (final d in _diaries) {'date': d['date'], 'diaryId': d['id'], 'mood': d['mood'], 'count': 1},
        ],
        'myDates': [_diaries.first['date']],
        'stats': {'count': _diaries.length, 'streak': 3, 'topMood': 1},
      }),
  ('GET', RegExp(r'^/group-rooms/\d+/todos$'), (_) => {
        'todos': [
          {'id': 't1', 'text': '숙소 예약하기', 'completed': true, 'createdBy': _me, 'createdAt': _iso(_today)},
          {'id': 't2', 'text': '렌터카 알아보기', 'completed': false, 'createdBy': _mina, 'createdAt': _iso(_today)},
        ],
        'total': 2,
        'completed': 1,
        'percent': 50,
      }),
  ('GET', RegExp(r'^/group-rooms/\d+/videos$'), (_) => _vault),
  ('GET', RegExp(r'^/character$'), (_) => {
        'stage': 'BLOOM',
        'stageDisplayName': '블룸',
        'level': 7,
        'exp': 64,
        'expForNextLevel': 100,
        'coin': 320,
        'equippedItems': <dynamic>[],
      }),
  ('GET', RegExp(r'^/titles'), (_) => <String, dynamic>{'titles': <dynamic>[]}),
];

List<Map<String, dynamic>> _notis() {
  String ago(int m) => DateTime.now().toUtc().subtract(Duration(minutes: m)).toIso8601String();
  Map<String, dynamic> n(String id, String type, String t, String msg, int m, bool read) => {
        'id': id, 'type': type, 'title': t, 'message': msg, 'groupRoomId': '101',
        'groupRoomName': '우리 가족', 'isRead': read, 'createdAt': ago(m),
      };
  return [
    n('n1', 'diary_created', '엄마가 그림일기를 남겼어요', '오늘 다 같이 트리 꾸민 날 🎄', 12, false),
    n('n2', 'schedule_created', '아빠가 일정을 추가했어요', '크리스마스 가족 저녁 · 12월 24일', 95, false),
    n('n3', 'comment_created', '동생이 댓글을 달았어요', '케이크는 내가 살게!', 60 * 5, true),
  ];
}
