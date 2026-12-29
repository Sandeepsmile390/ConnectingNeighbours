import 'package:url_launcher/url_launcher.dart';

Future<bool> openExternalUrl(String? rawUrl) async {
  final trimmed = (rawUrl ?? '').trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) return false;
  if (!const {'http', 'https', 'tel', 'mailto'}.contains(uri.scheme)) {
    return false;
  }
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

Future<bool> callPhoneNumber(String? phone) async {
  final cleaned = (phone ?? '').replaceAll(RegExp(r'[^\d+]'), '');
  if (cleaned.isEmpty) return false;
  return launchUrl(Uri(scheme: 'tel', path: cleaned));
}

