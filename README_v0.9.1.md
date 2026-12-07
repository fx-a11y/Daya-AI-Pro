# Daya AI Pro v0.9.1 — Analisis saham AS pada menu Analisis

## Perubahan
- Menu **Analisis Saham** kini memiliki pilihan pasar BEI dan Amerika.
- BEI tetap menggunakan mesin teknikal adaptif yang sudah ada.
- AS menggunakan aturan teknikal lama: harga di atas EMA20, EMA20 > EMA50 > EMA200, dan RSI14 50–70.
- Data AS diambil dari Yahoo Finance chart endpoint untuk candle harian hingga 5 tahun.
- Ticker AS menerima simbol seperti AAPL, MSFT, BRK-B.
- Ditambahkan validasi minimal 220 candle valid untuk menghitung EMA200.
- Ditampilkan harga, perubahan harian, EMA20/50/200, RSI14, ATR14, RVOL, dan level referensi jika setup terpenuhi.

## Cara memasang
1. Backup repository.
2. Ganti `lib/main.dart` dan `pubspec.yaml` dengan file dalam ZIP.
3. Jangan timpa `.github/workflows`, `license/devices.json`, atau file konfigurasi lain.
4. Commit ke branch `main`.
5. Jalankan GitHub Actions untuk membangun APK.
6. Pastikan versi aplikasi menjadi `0.9.1`.

## Catatan
- Ini adalah source update, bukan APK siap instal.
- Data Yahoo Finance bukan feed real-time terjamin dan dapat gagal/berubah.
- Analisis AS bersifat teknikal harian, bukan analisis fundamental/berita delapan pilar.
- Level entry/SL/TP merupakan referensi berbasis ATR, bukan instruksi order.
- Flutter Analyze dan build APK belum diverifikasi di lingkungan pembuatan ZIP.
