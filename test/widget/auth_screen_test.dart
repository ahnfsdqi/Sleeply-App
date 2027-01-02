import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sleeply/providers/auth_provider.dart';
import 'package:sleeply/screens/auth_screen.dart';
import 'package:sleeply/services/auth_service.dart';
import 'package:sleeply/services/local_cache_service.dart';
import 'package:sleeply/widgets/sleeply_mascot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Header Login menampilkan logo Sleeply dari assets dan bukan ikon kotak kuning lama',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final cache = await LocalCacheService.create();

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: AuthProvider(AuthService(cache), cache),
          child: MaterialApp(
            home: AuthScreen(onAuthSuccess: () {}),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Masuk ke Sleeply'), findsOneWidget);
      final logo = tester.widget<Image>(find.byType(Image));
      expect(logo.image, isA<AssetImage>());
      expect(
        (logo.image as AssetImage).assetName,
        'assets/images/sleeply_logo.png',
      );
      expect(logo.fit, BoxFit.contain);
      expect(find.byType(SleeplyMascot), findsNothing);

      // Placeholder email mode Masuk sudah memakai user@gmail.com.
      final emailField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'user@gmail.com',
      );
      expect(emailField, findsOneWidget);
      expect(find.text('mahasiswa@unida.gontor.ac.id'), findsNothing);
      expect(
        tester.widget<TextField>(emailField).controller?.text,
        'user@gmail.com',
      );

      // Mode Daftar Akun Baru memakai placeholder nama dan email yang baru.
      await tester.ensureVisible(find.text('Daftar Akun Baru'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Daftar Akun Baru'));
      await tester.pump();

      final nameField = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.hintText == 'Contoh: Username',
      );
      expect(nameField, findsOneWidget);
      expect(find.text('Contoh: Galih Muhammad'), findsNothing);
      expect(emailField, findsOneWidget);
      expect(find.text('mahasiswa@unida.gontor.ac.id'), findsNothing);
    },
  );
}
