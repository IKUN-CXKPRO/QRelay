import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'app.dart';
import 'features/updates/capability_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MobileScannerPlatform.instance.setWebBarcodeReader(
    WebBarcodeReader.barcodeDetector,
  );
  final CapabilityStore capabilityStore = CapabilityStore();
  await capabilityStore.load();
  runApp(QRelayApp(capabilityStore: capabilityStore));
}
