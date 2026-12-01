import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'kyc_sheet.dart';

/// The KYC route's child: just the sheet, so the phone route raises it over
/// the opener and the tablet route frames it as a dialog.
class KycScreen extends StatelessWidget {
  const KycScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      KycSheet(onClose: () => context.pop(), onComplete: (_) => context.pop());
}
