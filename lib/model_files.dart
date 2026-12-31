import 'types.dart';
import 'models_native.dart'
    if (dart.library.js_interop) 'models_web.dart'
    as storage;
export 'models_native.dart' if (dart.library.js_interop) 'models_web.dart';

// Pin each preset to the exact single-file GGUF published for this revision.
enum ModelPreset {
  gemma(
    'Gemma 4 E4B',
    'Default · needs more memory',
    ModelFile(
      'unsloth/gemma-4-E4B-it-GGUF',
      'gemma-4-E4B-it-Q4_K_M.gguf',
      'bfc15c382204943c3a8fff0c750b94ae2364d7a3',
      '85a896a047553e842f25297ee5b031d64ff30147d9c4af17b1e4b394cd1fab87',
      4977171584,
    ),
  ),
  gemmaSmall(
    'Gemma 4 E2B',
    'Smaller Gemma',
    ModelFile(
      'unsloth/gemma-4-E2B-it-GGUF',
      'gemma-4-E2B-it-Q4_K_M.gguf',
      '0314792d7f1f7e229411f620751375812bb9faf2',
      '740185b21d22ceb83a11c3aa62ad5842ef32c70f6096d756bbee85a1e4ec34b8',
      3106738272,
    ),
  ),
  liquid(
    'LFM2.5 1.2B Thinking',
    'Lightweight',
    ModelFile(
      'LiquidAI/LFM2.5-1.2B-Thinking-GGUF',
      'LFM2.5-1.2B-Thinking-Q4_K_M.gguf',
      'b71945805f7d4d87dabd73e26098d44bcad6c35f',
      '4a1e1824f71091f368137b6966094461019f6af3a5aadd96033bee59fc9eaeea',
      730899072,
    ),
  ),
  qwen(
    'Qwen 3.5 0.8B',
    'Smallest',
    ModelFile(
      'unsloth/Qwen3.5-0.8B-GGUF',
      'Qwen3.5-0.8B-Q4_K_M.gguf',
      '6ab461498e2023f6e3c1baea90a8f0fe38ab64d0',
      'bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517',
      532517120,
    ),
  ),
  custom('Custom Hugging Face ID', '', null);

  const ModelPreset(this.title, this.description, this.file);
  final String title, description;
  final ModelFile? file;
  static ModelPreset forFile(ModelFile f) =>
      values.where((v) => v.file?.digest == f.digest).firstOrNull ?? custom;
}

final defaultFile = ModelPreset.gemma.file!;

class ModelFile {
  final String repo, name, revision, digest;
  final int size;
  const ModelFile(this.repo, this.name, this.revision, this.digest, this.size);
  String get sizeLabel => size >= 1000000000
      ? '${(size / 1000000000).toStringAsFixed(2)} GB'
      : '${(size / 1000000).ceil()} MB';
  String get label => '$name · $sizeLabel';
  Uri get url => Uri.https('huggingface.co', '/$repo/resolve/$revision/$name');
  Data get json => {
    'repo': repo,
    'name': name,
    'revision': revision,
    'digest': digest,
    'size': size,
  };
  static bool validRepo(String id) =>
      RegExp(r'^[a-zA-Z0-9_][\w.-]{0,95}/[a-zA-Z0-9_][\w.-]{0,95}$')
          .hasMatch(id) &&
      !id.contains('..');
  bool get valid =>
      validRepo(repo) &&
      RegExp(r'^[0-9a-f]{40}$').hasMatch(revision) &&
      RegExp(r'^[0-9a-f]{64}$').hasMatch(digest) &&
      size > 4 &&
      RegExp(
        r'^[\w.-]+(/[\w.-]+)*\.gguf$',
        caseSensitive: false,
      ).hasMatch(name) &&
      !name.contains('..') &&
      !name.toLowerCase().contains('mmproj') &&
      !RegExp(r'-\d+-of-\d+\.gguf$', caseSensitive: false).hasMatch(name);
  static List<ModelFile> parse(String repo, Data data) {
    final result = <ModelFile>[];
    for (final f in data['siblings'] as List) {
      final item = ModelFile(
        repo,
        f['rfilename'],
        data['sha'],
        f['lfs']?['sha256'] ?? '',
        f['size'] ?? 0,
      );
      if (item.valid) result.add(item);
    }
    result.sort((a, b) => a.size.compareTo(b.size));
    if (result.isEmpty) {
      throw Problem('No single-file GGUF found. Try a public GGUF repository.');
    }
    return result;
  }

  static Future<List<ModelFile>> lookup(String repo) async {
    if (!validRepo(repo)) {
      throw Problem('Enter a Hugging Face ID like owner/model-GGUF.');
    }
    return storage.lookup(repo);
  }

  static Future<List<ModelFile>> installed() => storage.installed();
  factory ModelFile.fromJson(Data v) =>
      ModelFile(v['repo'], v['name'], v['revision'], v['digest'], v['size']);
}
