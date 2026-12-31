import 'dart:io';

import 'package:flutter/material.dart';
import 'package:twelve_cdt/priorities.dart';
import 'package:sdu_health_capital/vault.dart';
import 'package:sdu_health_capital/model_files.dart';
import 'package:sdu_health_capital/inference.dart';
import 'package:sdu_health_capital/reflection.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(
        body: Center(child: Text('SDU Health Capital • Offline fixture check')),
      ),
    ),
  );
  try {
    final vault = Vault(
      directory: await Directory.systemTemp.createTemp('hc-fixture'),
    );
    await vault.save([
      {'fictional': 1},
    ]);
    await vault.save([
      {'fictional': 2},
    ]);
    if ((await Vault(directory: vault.directory).load()).single['fictional'] !=
        2) {
      throw StateError('readback');
    }
    await vault.save([]);
    await vault.directory!.delete();
    debugPrint('VAULT OK');
    final model = ModelPreset.liquid.file!;
    final chat = Inference.local(model);
    final text = await chat.reply(
      conversation(
        [
          'Priority 1 · ${healthResources.first.$1}',
          'Priority 2 · ${healthResources.last.$1}',
        ],
        [],
        'What is one way I could focus on my top priority this week?',
      ),
    );
    debugPrint('FIXTURE: $text');
    await chat.close();
    debugPrint('MODEL OK');
    exit(0);
  } catch (e, st) {
    debugPrint('FAILED ${e.runtimeType} $e $st');
    exit(1);
  }
}
