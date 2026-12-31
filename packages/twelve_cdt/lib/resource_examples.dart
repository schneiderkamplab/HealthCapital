import 'package:twelve_cdt/language.dart';

// Examples for reflection, not additional questionnaire items or scoring rules.
List<List<(String, String)>> get resourceExamples => [
  for (final (i, group) in _resourceExamples.indexed)
    [
      for (final (j, pair) in group.indexed)
        (wordingFor('example.${i + 1}.$j', pair.$1), pair.$2),
    ],
];
const _resourceExamples = [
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
      'You feel left out when friends make plans without you.',
      'Ti senti in disparte quando gli amici fanno programmi senza di te.',
    ),
  ],
  [
    (
      'A regular call helps you feel close to a relative who lives far away.',
      'Una telefonata regolare ti fa sentire vicino a un familiare che vive lontano.',
    ),
    (
      'You talk through a difficult decision with someone in your family.',
      'Parli di una decisione difficile con una persona della tua famiglia.',
    ),
    (
      'After you disagree with a relative, you find it hard to relax.',
      'Dopo una discussione con un familiare, fai fatica a rilassarti.',
    ),
  ],
  [
    (
      'You learn that several relatives had the same illness.',
      'Scopri che più familiari hanno avuto la stessa malattia.',
    ),
    (
      'You remember how an illness affected one of your grandparents.',
      'Ricordi come una malattia ha cambiato la vita di uno dei tuoi nonni.',
    ),
    (
      'You know little about your family’s health history and wonder what that means for you.',
      'Conosci poco la storia sanitaria della famiglia e ti chiedi cosa significhi per te.',
    ),
  ],
  [
    (
      'You send your doctor a message about pain that comes and goes and get a written reply.',
      'Scrivi al medico per un dolore che va e viene e ricevi una risposta scritta.',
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
  [
    (
      'Public funding keeps a clinic open near your home.',
      'I fondi pubblici permettono a un ambulatorio vicino a casa di restare aperto.',
    ),
    (
      'The government makes prevention a priority in its health plans.',
      'Il governo dà priorità alla prevenzione nei suoi piani sanitari.',
    ),
    (
      'The government gives hospitals money to hire more nurses.',
      'Il governo dà fondi agli ospedali per assumere più infermieri.',
    ),
  ],
  [
    (
      'Your pharmacy offers leaflets about staying healthy in hot weather.',
      'La farmacia offre opuscoli su come proteggersi dal caldo.',
    ),
    (
      'Very little information is available about a rare illness.',
      'Su una malattia rara sono disponibili poche informazioni.',
    ),
    (
      'A patient group holds a meeting about living with an illness.',
      'Un’associazione di pazienti organizza un incontro su come convivere con una malattia.',
    ),
  ],
  [
    (
      'You left school early to start working.',
      'Hai lasciato la scuola presto per iniziare a lavorare.',
    ),
    (
      'You learned a trade through an apprenticeship.',
      'Hai imparato un mestiere con un apprendistato.',
    ),
    (
      'You went back to studying as an adult.',
      'Hai ripreso gli studi in età adulta.',
    ),
  ],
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
      'You understand a conversation in another language even if you rarely speak it.',
      'Capisci una conversazione in un’altra lingua anche se la parli di rado.',
    ),
  ],
  [
    (
      'You can borrow a smartphone to book a visit.',
      'Puoi farti prestare uno smartphone per prenotare una visita.',
    ),
    (
      'You share a computer and can only use it in the evening.',
      'Condividi un computer e puoi usarlo solo la sera.',
    ),
    (
      'You have access to a watch that tracks your steps.',
      'Hai a disposizione un orologio che conta i passi.',
    ),
  ],
  [
    (
      'You can pay for a prescription before payday.',
      'Puoi pagare un farmaco prima che arrivi lo stipendio.',
    ),
    (
      'You wait until next month to have enough money for a dental visit.',
      'Aspetti il mese prossimo per avere abbastanza soldi per una visita dal dentista.',
    ),
    (
      'You have to weigh the cost of several therapy sessions against other bills.',
      'Devi valutare il costo di più sedute di terapia insieme alle altre spese.',
    ),
  ],
  [
    (
      'Your budget affects which fruit and vegetables you buy.',
      'Il tuo budget incide sulla scelta della frutta e della verdura.',
    ),
    (
      'The fish you prefer for its freshness costs more than you can afford.',
      'Il pesce che preferisci per la sua freschezza costa più di quanto puoi spendere.',
    ),
    (
      'Your budget leaves room for the fresh or organic food you like.',
      'Il tuo budget ti permette di comprare i prodotti freschi o biologici che preferisci.',
    ),
  ],
  [
    (
      'When plans change suddenly, you can usually stay calm.',
      'Quando i programmi cambiano all’improvviso, di solito riesci a mantenere la calma.',
    ),
    (
      'On a busy day, you find it hard to deal with one more demand.',
      'In una giornata piena di impegni fai fatica ad affrontare un’altra richiesta.',
    ),
    (
      'After an argument, you can usually settle down again.',
      'Dopo un litigio di solito riesci a ritrovare la calma.',
    ),
  ],
];
