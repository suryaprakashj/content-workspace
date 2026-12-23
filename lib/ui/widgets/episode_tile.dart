import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/models.dart';
import '../screens/episode_screen.dart';
import 'common.dart';

/// One row for an episode, with where it lives and its status.
class EpisodeContextTile extends StatelessWidget {
  const EpisodeContextTile({super.key, required this.item, this.showSchedule = false});
  final EpisodeWithContext item;
  final bool showSchedule;

  @override
  Widget build(BuildContext context) {
    final e = item.episode;
    final schedule = e.pubSchedule == null
        ? null
        : DateFormat('EEE d MMM · h:mm a').format(DateTime.fromMillisecondsSinceEpoch(e.pubSchedule!));
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EpisodeScreen(episodeId: e.id))),
      child: Row(
        children: [
          PlatformTag(item.account.platform),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ep ${e.numberLabel} · ${e.title}',
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  showSchedule && schedule != null ? '$schedule · ${item.account.name}' : '${item.account.name} › ${item.story.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: mutedColor(context)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusChip(e.status),
        ],
      ),
    );
  }
}
