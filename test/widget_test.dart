
import 'package:flutter_test/flutter_test.dart';
import 'package:lapor_in_app/main.dart';

void main() {
  testWidgets(
    'Aplikasi menampilkan LoginPage saat belum login',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MyApp(
          checkSessionOverride: () async => false,
          loginOverride: (nimNip, password) async {},
        ),
      );

      // Memberi kesempatan AuthGate menyelesaikan pengecekan sesi.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));

      // Memastikan halaman login muncul.
      expect(find.text('LAPOR-IN'), findsOneWidget);
      expect(find.text('NIM / NIP'), findsOneWidget);
      expect(find.text('Kata Sandi'), findsOneWidget);
      expect(find.text('Masuk ke Akun'), findsOneWidget);
    },
  );
}
