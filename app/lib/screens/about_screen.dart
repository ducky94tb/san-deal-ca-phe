import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../ui.dart';

/// What the app is, who it is not affiliated with, privacy, feedback.
/// Both stores ask for these to be reachable inside the app.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.state(context);
    final telemetry = AppScope.telemetryOf(context);
    final s = state.settings;
    final uid = AppScope.communityOf(context)?.userId;

    void open(String url) =>
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

    return Scaffold(
      appBar: AppBar(title: const Text('Giới thiệu')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Săn Deal', style: theme.textTheme.headlineSmall),
            FutureBuilder(
              future: PackageInfo.fromPlatform(),
              builder: (context, snap) => Text(
                snap.hasData
                    ? 'Phiên bản ${snap.data!.version} (${snap.data!.buildNumber})'
                    : '',
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Săn Deal tổng hợp các chương trình ưu đãi được đăng công khai trên '
              'trang của ví điện tử, ngân hàng và chương trình khách hàng thân thiết. '
              'App không bán voucher, không thu tiền và không liên kết với các thương hiệu '
              'được nhắc đến. Tên và nhãn hiệu thuộc về chủ sở hữu.',
            ),
            const SizedBox(height: 8),
            Text(
              'Thể lệ có thể thay đổi bất cứ lúc nào: luôn kiểm tra ở trang gốc trước khi dùng.',
              style: theme.textTheme.bodySmall,
            ),
          ]),
        ),
        const Divider(),
        SwitchListTile(
          title: const Text('Gửi thống kê ẩn danh'),
          subtitle: const Text('Báo lỗi và số lần mở deal. Không gồm thông tin cá nhân.'),
          value: s.shareStats,
          onChanged: (v) async {
            await state.updateSettings(s.copyWith(shareStats: v));
            await telemetry.setEnabled(v);
          },
        ),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Chính sách quyền riêng tư'),
          onTap: () => open(privacyUrl),
        ),
        ListTile(
          leading: const Icon(Icons.help_outline),
          title: const Text('Hỗ trợ, góp ý, báo deal sai'),
          subtitle: const Text('Câu hỏi thường gặp, yêu cầu gỡ nội dung hoặc xoá dữ liệu'),
          onTap: () => open(supportUrl),
        ),
        if (uid != null)
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Mã ẩn danh của bạn'),
            subtitle: Text('$uid\nGhi kèm mã này khi muốn xoá phiếu báo và deal đã gửi. Chạm để sao chép.'),
            isThreeLine: true,
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: uid));
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Đã sao chép mã ẩn danh')));
              }
            },
          ),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Giấy phép mã nguồn mở'),
          onTap: () => showLicensePage(context: context, applicationName: 'Săn Deal'),
        ),
      ]),
    );
  }
}
