part of 'editor.dart';

const _resourceIcons = [
  Icons.people_alt_outlined,
  Icons.family_restroom_outlined,
  Icons.account_tree_outlined,
  Icons.forum_outlined,
  Icons.account_balance_outlined,
  Icons.manage_search_outlined,
  Icons.school_outlined,
  Icons.translate_rounded,
  Icons.devices_outlined,
  Icons.medication_outlined,
  Icons.shopping_basket_outlined,
  Icons.spa_outlined,
];

class _ResourceIcon extends StatelessWidget {
  const _ResourceIcon(this.index);
  final int index;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      backgroundColor: mint,
      radius: 17,
      child: Icon(_resourceIcons[index], color: pine, size: 21),
    ),
  );
}

class _HelpButton extends StatelessWidget {
  const _HelpButton(this.index, this.it);
  final int index;
  final bool it;
  @override
  Widget build(BuildContext context) {
    final title = _resource(index, it);
    final examples = resourceExamples[index];
    return IconButton(
      key: ValueKey('help-$index'),
      tooltip: it ? 'Spiegazione di $title' : tr("Explain {0}", [title]),
      style: IconButton.styleFrom(minimumSize: const Size.square(48)),
      icon: const Icon(Icons.help_outline_rounded, color: pine),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          icon: Center(child: _ResourceIcon(index)),
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                it
                    ? 'Ecco alcuni esempi possibili.'
                    : tr('Here are a few examples. Yours may be different.'),
                style: small,
              ),
              const SizedBox(height: 10),
              for (final (i, pair) in examples.indexed)
                Padding(
                  key: ValueKey('example-$index-$i'),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ExcludeSemantics(
                        child: Padding(
                          padding: EdgeInsets.only(top: 7, right: 10),
                          child: CircleAvatar(radius: 3, backgroundColor: pine),
                        ),
                      ),
                      Expanded(child: Text(wording(pair, it))),
                    ],
                  ),
                ),
              gap,
              Text(
                it
                    ? 'Quanto conta per la tua salute?'
                    : tr('How much does this matter to your health?'),
                style: strong,
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(it ? 'Chiudi' : tr('Close')),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourceHeading extends StatelessWidget {
  const _ResourceHeading(this.index, this.it);
  final int index;
  final bool it;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      _ResourceIcon(index),
      const SizedBox(width: 10),
      Expanded(
        child: Semantics(
          header: true,
          child: Text('${index + 1} · ${_resource(index, it)}', style: strong),
        ),
      ),
      _HelpButton(index, it),
    ],
  );
}
