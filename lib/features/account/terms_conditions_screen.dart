import 'package:flutter/material.dart';

import '../web/in_app_web_screen.dart';

/// The website's legal terms are the canonical source and are displayed
/// inside the app so revisions do not leave the mobile copy outdated.
class TermsConditionsScreen extends StatelessWidget {
  const TermsConditionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const InAppWebScreen(
      title: 'شرایط و قوانین',
      url: 'https://alishams.ir/terms.html',
    );
  }
}
