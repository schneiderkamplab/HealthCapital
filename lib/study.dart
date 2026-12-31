import 'package:twelve_cdt/language.dart';

import 'dart:async';
import 'dart:convert';

import 'request_native.dart' if (dart.library.js_interop) 'request_web.dart';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'dart:math';

import 'package:crypto/crypto.dart';

import 'types.dart';

import 'package:twelve_cdt/priorities.dart';

import 'hcq.dart';
import 'hcq_order.dart';

const studyHost = 'nextcloud.sdu.dk';

Uri fileDrop(String share, String filename) {
  final u = Uri.tryParse(share.trim());
  final m = u == null
      ? null
      : RegExp(r'^(/nextcloud)?/(?:index\.php/)?s/([A-Za-z0-9_-]+)/?$')
            .firstMatch(u.path);
  if (u == null ||
      u.scheme != 'https' ||
      u.host != studyHost ||
      u.port != 443 ||
      u.userInfo.isNotEmpty ||
      u.hasQuery ||
      u.hasFragment ||
      m == null ||
      !RegExp(r'^[a-zA-Z0-9_-]+\.json$').hasMatch(filename)) {
    throw Problem(
      tr('Use the original HTTPS File Drop link from nextcloud.sdu.dk.'),
    );
  }
  return Uri.https(
    studyHost,
    '${m[1] ?? ''}/public.php/dav/files/${m[2]}/$filename',
  );
}

bool canShare(Data e) => e.containsKey('circles')
    ? validDrawing({
        'circles': e['circles'],
        'note': e['note'],
      }, allowPartial: true)
    : validHcq({'instrument': e['instrument'], 'answers': e['answers']});

Iterable<Data> localDiscussions(Data entry) sync* {
  for (final e in (entry['guidedChats'] as List? ?? const []).cast<Data>()) {
    if (e['local'] == true) {
      yield {
        for (final key in [
          'resource',
          'opening',
          'local',
          'sentAt',
          'message',
          'reply',
          'repliedAt',
        ])
          if (e.containsKey(key)) key: e[key],
      };
    }
  }
}

class Submission {
  Submission._(this.destination, this.json);
  final Uri destination;
  final String json;
  String get receipt =>
      sha256.convert(utf8.encode(json)).toString().substring(0, 12);
  String get filename => destination.pathSegments.last;
  factory Submission.prepare(
    String link,
    List<Data> items, {
    String? amends,
    bool includeText = false,
    bool includeId = false,
    bool includeHistory = false,
    bool includeGuidedChats = false,
    List<Data> transcript = const [],
  }) {
    if (items.isEmpty && transcript.isEmpty) {
      throw Problem(tr('Select an entry first.'));
    }
    Object? filterAnswer(dynamic v) =>
        v is Data && !includeText ? {'selected': v['selected']} : v;
    final records = <Data>[];
    for (final e in items) {
      final drawing = e.containsKey('circles');
      final history = includeHistory ? e['history'] : null;
      final extra = <String, dynamic>{'history': ?history};
      if (drawing) {
        final response = <String, dynamic>{
          'circles': e['circles'],
          'note': e['note'],
          ...extra,
        };
        if (!validDrawing(response, allowPartial: true)) {
          throw Problem(tr('Invalid drawing.'));
        }
        records.add({
          'instrument': usesExplicitZero(response)
              ? explicitZeroVersion
              : (e['circles'] as List).contains(null)
              ? '12-CDT-digital-3'
              : (e['circles'] as List).any((c) => c.containsKey('outline'))
              ? '12-CDT-digital-2'
              : '12-CDT-digital-1',
          'circles': e['circles'],
          if (e.containsKey('resourceOrder'))
            'resourceOrder': [for (final i in resourceOrder(e)) i + 1],
          if (includeText) 'note': e['note'],
          if (includeGuidedChats && localDiscussions(e).isNotEmpty)
            'guidedChats': localDiscussions(e).toList(),
          ...extra,
        });
      } else {
        final answers = e['answers'] as Data;
        if (!validHcq({
          'instrument': e['instrument'],
          'answers': answers,
          ...extra,
        })) {
          throw Problem(tr('Invalid questionnaire.'));
        }
        records.add({
          'instrument': hcqVersion,
          ...HcqOrder.restore(e).metadata,
          if (history != null)
            'history': {
              ...history as Data,
              'events': [
                for (final Data event in history['events'])
                  if (includeId || event['item'] != '1.1')
                    {...event, 'value': filterAnswer(event['value'])},
              ],
            },
          'answers': {
            for (final a in answers.entries)
              if (a.key != '1.1' || includeId) a.key: filterAnswer(a.value),
          },
        });
      }
    }
    if (transcript.isNotEmpty) {
      if (transcript.length.isOdd) {
        throw Problem(tr('Finish the reply first.'));
      }
      final turns = <Data>[];
      for (final (i, m) in transcript.indexed) {
        final role = i.isEven ? 'user' : 'assistant';
        if (m['role'] != role || m['content'] is! String) {
          throw Problem(tr('Unexpected chat format.'));
        }
        turns.add({'role': role, 'content': m['content']});
      }
      records.add({'instrument': 'local-chat-v1', 'messages': turns});
    }
    final random = Random.secure();
    final id = base64Url.encode(List.generate(18, (_) => random.nextInt(256)));
    return Submission._(
      fileDrop(link, 'health-capital-$id.json'),
      const JsonEncoder.withIndent('  ').convert({
        'schema': 'health-capital-v1',
        'amendsReceipt': ?amends,
        'records': records,
      }),
    );
  }
}

Future<void> sendStudy(Submission upload, String password) async {
  final http = JsonRequest();
  try {
    final res = await http
        .send('PUT', upload.destination, {
          'X-Requested-With': 'XMLHttpRequest',
          'If-None-Match': '*',
          if (password.isNotEmpty)
            'Authorization':
                'Basic ${base64Encode(utf8.encode('anonymous:$password'))}',
        }, upload.json)
        .timeout(const Duration(seconds: 60));
    if (res.statusCode != 201) {
      throw Problem(switch (res.statusCode) {
        401 || 403 => tr('Check the File Drop link, permissions and password.'),
        412 => tr(
          'This file already exists. Ask the study team to verify receipt.',
        ),
        _ => tr(
          "Upload not confirmed (HTTP {0}). Verify receipt before trying again.",
          [res.statusCode],
        ),
      });
    }
  } on Problem {
    rethrow;
  } catch (_) {
    throw Problem(
      kIsWeb
          ? tr(
              'Upload unconfirmed. The server may block browser uploads. Check with the study team before retrying.',
            )
          : tr(
              'Could not confirm upload. Check with the study team before retrying.',
            ),
    );
  } finally {
    http.cancel();
  }
}
