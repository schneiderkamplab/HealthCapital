import 'package:twelve_cdt/language.dart';
import 'package:flutter/material.dart';

import 'resource_guide.dart';

class GuideBar extends StatelessWidget {
  const GuideBar({
    super.key,
    required this.guide,
    required this.navigate,
    required this.enabled,
  });
  final ResourceGuide guide;
  final void Function(GuideAction action, {int? target}) navigate;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final current = guide.current;
    final paused = current == null;
    final last = guide.queue.length == 1;
    final status = guide.finished
        ? tr('Guide complete')
        : paused
        ? tr('Guide paused')
        : guide.name(current);
    return Material(
      color: const Color(0xffe6f4ec),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    status,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  tr("{0}/{1} done", [guide.covered, guide.topics.length]),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!paused)
                  IconButton(
                    tooltip: tr('Pause guide'),
                    onPressed: enabled
                        ? () => navigate(GuideAction.pause)
                        : null,
                    icon: const Icon(Icons.pause_circle_outline),
                  ),
                if (guide.previous.isNotEmpty)
                  PopupMenuButton<int>(
                    enabled: enabled,
                    tooltip: tr('Revisit a resource'),
                    onSelected: (i) => navigate(GuideAction.revisit, target: i),
                    itemBuilder: (_) => [
                      for (final i in guide.previous)
                        PopupMenuItem(
                          value: i,
                          child: Text(
                            '${guide.name(i)}${guide.skipped.contains(i) ? " · ${tr('Skipped')}" : ""}',
                          ),
                        ),
                    ],
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 6,
                      ),
                      child: Text(tr('Revisit ▾')),
                    ),
                  ),
                if (!paused)
                  TextButton(
                    onPressed: enabled
                        ? () => navigate(GuideAction.skip)
                        : null,
                    child: Text(tr('Skip')),
                  ),
                if (!guide.finished)
                  FilledButton(
                    onPressed: enabled
                        ? () => navigate(
                            paused ? GuideAction.start : GuideAction.next,
                          )
                        : null,
                    child: Text(
                      paused
                          ? tr('Resume')
                          : last
                          ? tr('Finish')
                          : tr('Next'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
