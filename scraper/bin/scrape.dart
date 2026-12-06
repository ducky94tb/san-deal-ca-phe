import 'dart:convert';
import 'dart:io';

import 'package:deal_core/deal_core.dart';
import 'package:deal_scraper/deal_scraper.dart';

const usage = '''
Collects promos and writes the deals feed.

  dart run bin/scrape.dart --out public/deals.json [options]

  --out <file>          where to write deals.json (required)
  --previous <file|url> last published feed, to keep old deals and spot new ones
                        (defaults to --out if that file exists)
  --sources a,b         momo,vpbank,skyjoy,techcombank,acb,vnpay (default: all)
  --seed <url>          extra MoMo post to read (repeatable)
  --seed-file <file>    file of MoMo post URLs, one per line (# comments ok)
  --refresh             re-read pages even for deals already in the feed, and
                        read every source now (ignore per-source intervals)
  --notify              push new hot deals via FCM; needs FCM_SERVICE_ACCOUNT
                        (service-account JSON). Skipped on the very first run.
  --push-test           also push the top hot deal in the feed, marked "[Thử]",
                        to check phones receive notifications (needs the same env)

  With FCM_SERVICE_ACCOUNT set, it also reads Firestore: deals users sent in
  that you approved (submissions, status "approved") join the feed, and users'
  "còn dùng được / hết mã" reports are counted onto each deal.
''';

Future<void> main(List<String> args) async {
  String? out, previousArg;
  var sourceNames = ['momo', 'vpbank', 'skyjoy', 'techcombank', 'acb', 'vnpay'];
  final seeds = <String>[];
  var refresh = false, notify = false, pushTest = false;
  for (var i = 0; i < args.length; i++) {
    String next() => i + 1 < args.length ? args[++i] : _die('${args[i]} needs a value');
    switch (args[i]) {
      case '--out':
        out = next();
      case '--previous':
        previousArg = next();
      case '--sources':
        sourceNames = next().split(',').map((s) => s.trim()).toList();
      case '--seed':
        seeds.add(next());
      case '--seed-file':
        seeds.addAll(File(next())
            .readAsLinesSync()
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty && !l.startsWith('#')));
      case '--refresh':
        refresh = true;
      case '--notify':
        notify = true;
      case '--push-test':
        pushTest = true;
      case '-h' || '--help':
        stdout.write(usage);
        return;
      default:
        _die('unknown option ${args[i]}');
    }
  }
  if (out == null) _die('--out is required');

  final fetcher = HttpFetcher();
  final previous = await _loadPrevious(previousArg ?? out, fetcher);
  stdout.writeln(previous == null
      ? 'No previous feed: first run.'
      : 'Previous feed: ${previous.deals.length} deal(s) from ${previous.generatedAt}.');

  final sources = <PromoSource>[
    for (final n in sourceNames)
      switch (n) {
        'momo' => MomoSource(seedUrls: seeds),
        'vpbank' => VpbankSource(),
        'skyjoy' => SkyjoySource(),
        'techcombank' => TechcombankSource(),
        'acb' => AcbSource(),
        'vnpay' => VnpaySource(),
        _ => _die('unknown source $n'),
      },
  ];
  final ctx = ScrapeContext(
    fetcher: fetcher,
    known: refresh ? const {} : {for (final d in previous?.deals ?? <Deal>[]) d.id: d},
    now: DateTime.now(),
  );
  final result =
      await runSources(sources: sources, ctx: ctx, previous: previous, force: refresh);
  fetcher.close();
  final (feed, community) = await _community(result.feed, ctx.now);
  final newDeals = [...result.newDeals, ...community];

  final file = File(out)..parent.createSync(recursive: true);
  file.writeAsStringSync(const JsonEncoder.withIndent(' ').convert(feed.toJson()));
  final hot = newDeals.where(isHot).toList();
  stdout.writeln('Wrote ${feed.deals.length} deal(s) to $out; '
      '${newDeals.length} new, ${hot.length} hot.');
  for (final d in newDeals) {
    stdout.writeln('  ${isHot(d) ? '🔥' : '  '} [${d.brandId}] ${dealHeadline(d)} — ${d.title}');
  }

  if (notify && hot.isNotEmpty) {
    await _notify(hot, firstRun: previous == null);
  }
  if (pushTest) {
    final top = feed.deals.where(isHot).take(1).toList();
    if (top.isEmpty) {
      stdout.writeln('Push test: no hot deal in the feed to send.');
    } else {
      await _notify(top, firstRun: false, titlePrefix: '[Thử] ');
    }
  }
  if (result.errors.length == sources.length) exit(1);
}

/// Approved user deals and report counts from Firestore. Whatever cannot be
/// read is left as the feed has it.
Future<(DealFeed, List<Deal>)> _community(DealFeed feed, DateTime now) async {
  final json = Platform.environment['FCM_SERVICE_ACCOUNT'];
  if (json == null || json.trim().isEmpty) {
    stdout.writeln('FCM_SERVICE_ACCOUNT not set: no community deals or reports.');
    return (feed, const <Deal>[]);
  }
  FirestoreReader? db;
  List<Deal>? approved;
  Map<String, ReportCount>? reports;
  try {
    db = await FirestoreReader.fromServiceAccountJson(json);
    try {
      approved = [
        for (final doc in await db.query('submissions', whereEquals: ('status', 'approved')))
          if (communityDeal(doc) case final d?) d,
      ];
      stdout.writeln('community: ${approved.length} approved deal(s)');
    } catch (e) {
      stderr.writeln('community: could not read submissions: $e');
    }
    try {
      reports = countReports(await db.query('reports'), now: now.toUtc());
      stdout.writeln('community: reports on ${reports.length} deal(s)');
    } catch (e) {
      stderr.writeln('community: could not read reports: $e');
    }
  } catch (e) {
    stderr.writeln('community: Firestore sign-in failed: $e');
  } finally {
    db?.close();
  }
  return applyCommunity(feed, approved: approved, reports: reports, now: now);
}

Future<void> _notify(List<Deal> hot,
    {required bool firstRun, String titlePrefix = ''}) async {
  if (firstRun) {
    stdout.writeln('First run: not sending ${hot.length} push(es).');
    return;
  }
  final json = Platform.environment['FCM_SERVICE_ACCOUNT'];
  if (json == null || json.trim().isEmpty) {
    stdout.writeln('FCM_SERVICE_ACCOUNT not set: not sending pushes.');
    return;
  }
  final fcm = await FcmNotifier.fromServiceAccountJson(json);
  for (final d in hot) {
    try {
      await fcm.send(d, titlePrefix: titlePrefix);
      stdout.writeln('Pushed ${d.id}');
    } catch (e) {
      stderr.writeln('Push failed for ${d.id}: $e');
    }
  }
  fcm.close();
}

Future<DealFeed?> _loadPrevious(String where, Fetcher fetcher) async {
  try {
    final String text;
    if (where.startsWith('http')) {
      text = await fetcher.get(Uri.parse(where));
    } else {
      final f = File(where);
      if (!f.existsSync()) return null;
      text = f.readAsStringSync();
    }
    return DealFeed.fromJson((jsonDecode(text) as Map).cast<String, Object?>());
  } catch (e) {
    stderr.writeln('Could not read previous feed $where: $e');
    return null;
  }
}

Never _die(String msg) {
  stderr.writeln('$msg\n\n$usage');
  exit(64);
}
