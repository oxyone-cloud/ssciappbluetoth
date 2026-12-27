import 'package:url_launcher/url_launcher.dart';

class SamsaraLauncher {
  static const String _driverBase = 'samsaradriver://navigate/';
  static const String fleetUrl = 'https://d.samsara.com/';
  static const String _driverPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=com.samsara.driver';

  static Future<bool> openDriverRoute(
    String route, {
    String? templateUuid,
  }) async {
    final path = route == 'forms_submission_page' && templateUuid != null
        ? 'forms_submission_page/${Uri.encodeComponent(templateUuid)}'
        : route;

    final uri = Uri.parse('$_driverBase$path');

    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }

    // Fallback si Samsara Driver n'est pas installé
    final storeUri = Uri.parse(_driverPlayStoreUrl);
    return launchUrl(storeUri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openFleetApp() async {
    final uri = Uri.parse(fleetUrl);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
