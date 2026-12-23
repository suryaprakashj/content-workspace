import 'package:flutter_test/flutter_test.dart';

import 'package:content_workspace/data/models.dart';

void main() {
  test('hashtags are split on spaces and commas', () {
    expect(splitTags('#anime, #story  fantasy'), ['#anime', '#story', 'fantasy']);
  });

  test('account initials', () {
    final a = Account(id: '1', platform: SocialPlatform.youtube, name: 'Anime Tales');
    expect(a.initials, 'AT');
  });

  test('episode round-trips through a map', () {
    final e = Episode(id: 'e', storyId: 's', accountId: 'a', number: 2, title: 'Ep', status: EpisodeStatus.scheduled);
    final back = Episode.fromMap(e.toMap());
    expect(back.status, EpisodeStatus.scheduled);
    expect(back.numberLabel, '02');
  });
}
