part of 'editor.dart';

// Examples for reflection, not additional questionnaire items or scoring rules.
const _examples = [
  (
    Icons.people_alt_outlined,
    [
      (
        'A friend listens when you’re worried.',
        'Una persona amica ti ascolta quando sei in pensiero.',
      ),
      (
        'You meet a friend for a regular walk.',
        'Ti trovi regolarmente con un amico per fare una passeggiata.',
      ),
      (
        'A friend gives you a lift to an appointment.',
        'Un’amica ti accompagna in auto a una visita.',
      ),
    ],
  ),
  (
    Icons.family_restroom_outlined,
    [
      (
        'A relative looks after the children so you can rest.',
        'Un familiare si occupa dei bambini per farti riposare.',
      ),
      (
        'You talk through a difficult decision with someone in your family.',
        'Parli di una decisione difficile con una persona della tua famiglia.',
      ),
      (
        'Family disagreements make it hard to unwind at home.',
        'I contrasti in famiglia rendono difficile rilassarti a casa.',
      ),
    ],
  ),
  (
    Icons.account_tree_outlined,
    [
      (
        'You learn that several relatives had the same illness.',
        'Scopri che più familiari hanno avuto la stessa malattia.',
      ),
      (
        'A relative’s experience helps you decide what to ask your doctor.',
        'L’esperienza di un familiare ti aiuta a capire cosa chiedere al medico.',
      ),
      (
        'You know little about your family’s health history and wonder what that means for you.',
        'Conosci poco la storia sanitaria della famiglia e ti chiedi cosa significhi per te.',
      ),
    ],
  ),
  (
    Icons.forum_outlined,
    [
      (
        'You find words to describe pain that comes and goes.',
        'Trovi le parole per descrivere un dolore che va e viene.',
      ),
      (
        'A nurse takes your concerns seriously and gives you time to ask questions.',
        'Un’infermiera prende sul serio i tuoi dubbi e ti lascia tempo per le domande.',
      ),
      (
        'You and your doctor discuss what could work around your shifts.',
        'Parli con il medico di come conciliare le cure con i turni di lavoro.',
      ),
    ],
  ),
  (
    Icons.account_balance_outlined,
    [
      (
        'Public funding keeps a clinic open near your home.',
        'I fondi pubblici permettono a un ambulatorio vicino a casa di restare aperto.',
      ),
      (
        'A public programme offers check-ups without a fee.',
        'Un programma pubblico offre controlli gratuiti.',
      ),
      (
        'Funding for more staff changes how long people wait for a visit.',
        'I fondi per assumere personale cambiano i tempi di attesa per una visita.',
      ),
    ],
  ),
  (
    Icons.manage_search_outlined,
    [
      (
        'The pharmacy has a leaflet you can understand.',
        'In farmacia trovi un opuscolo scritto in modo chiaro.',
      ),
      (
        'You can check a claim from social media on a public health website.',
        'Puoi verificare una notizia letta sui social sul sito di un ente sanitario.',
      ),
      (
        'A patient group explains where to find local services.',
        'Un’associazione di pazienti ti spiega dove trovare i servizi della zona.',
      ),
    ],
  ),
  (
    Icons.school_outlined,
    [
      (
        'Skills from school help you read a medicine label.',
        'Ciò che hai imparato a scuola ti aiuta a leggere l’etichetta di un farmaco.',
      ),
      (
        'Training at work helps you spot a safety hazard.',
        'La formazione sul lavoro ti aiuta a riconoscere un pericolo.',
      ),
      (
        'A course teaches you how to compare two sets of figures about health.',
        'Un corso ti insegna a confrontare due serie di dati sulla salute.',
      ),
    ],
  ),
  (
    Icons.translate_rounded,
    [
      (
        'You understand a pharmacist while travelling abroad.',
        'Capisci ciò che dice un farmacista quando sei all’estero.',
      ),
      (
        'You read health information that isn’t available in your first language.',
        'Leggi informazioni sulla salute che non trovi nella tua lingua madre.',
      ),
      (
        'You follow a discussion in an international patient group.',
        'Segui una conversazione in un gruppo internazionale di pazienti.',
      ),
    ],
  ),
  (
    Icons.devices_outlined,
    [
      (
        'You use a phone to book a visit.',
        'Usi il telefono per prenotare una visita.',
      ),
      (
        'A shared computer gives you little privacy to read test results.',
        'Con un computer condiviso hai poca privacy quando leggi i referti.',
      ),
      (
        'A reliable connection lets you join a video appointment.',
        'Una connessione stabile ti permette di fare una visita in video.',
      ),
    ],
  ),
  (
    Icons.medication_outlined,
    [
      (
        'You can pay for a prescription before payday.',
        'Puoi pagare un farmaco prima che arrivi lo stipendio.',
      ),
      (
        'The cost of a dental visit affects when you book it.',
        'Il costo di una visita dal dentista incide su quando la prenoti.',
      ),
      (
        'You have to weigh the cost of several therapy sessions against other bills.',
        'Devi valutare il costo di più sedute di terapia insieme alle altre spese.',
      ),
    ],
  ),
  (
    Icons.shopping_basket_outlined,
    [
      (
        'Your budget affects which fruit and vegetables you buy.',
        'Il tuo budget incide sulla scelta della frutta e della verdura.',
      ),
      (
        'A rise in food prices changes the meals you can afford.',
        'Il rincaro dei generi alimentari cambia i pasti che puoi permetterti.',
      ),
      (
        'You can afford foods that meet a particular dietary need.',
        'Puoi permetterti alimenti adatti a un’esigenza alimentare specifica.',
      ),
    ],
  ),
  (
    Icons.spa_outlined,
    [
      (
        'You recognise when you’re getting overwhelmed and pause.',
        'Ti accorgi che la tensione sta diventando eccessiva e fai una pausa.',
      ),
      (
        'You talk through a setback with someone you trust.',
        'Parli di una difficoltà con una persona di fiducia.',
      ),
      (
        'Sharing a task gives you time to recover after a difficult day.',
        'Dividere un compito con qualcuno ti dà tempo per riprenderti dopo una giornata difficile.',
      ),
    ],
  ),
];

class _ResourceIcon extends StatelessWidget {
  const _ResourceIcon(this.index);
  final int index;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      backgroundColor: mint,
      radius: 17,
      child: Icon(_examples[index].$1, color: pine, size: 21),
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
    final example = _examples[index];
    return IconButton(
      key: ValueKey('help-$index'),
      tooltip: it ? 'Spiegazione di $title' : 'Explain $title',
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
              for (final (i, pair) in example.$2.indexed)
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
                    : 'How much does this matter to your health?',
                style: strong,
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(it ? 'Chiudi' : 'Close'),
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
