# Daya AI Pro v0.8.0 — Backtest Comparison Foundation

## Yang benar-benar berubah
- Versi aplikasi dinaikkan ke 0.8.0+10.
- Halaman Backtest memiliki pilihan metode A (Teknikal) dan B (8 Pilar).
- Mode A mempertahankan mesin historis yang sudah ada: EMA20/50/200, RSI 50–70, entry pada open candle berikutnya, SL 1.5 ATR, TP 3 ATR, horizon maksimum 20 candle.
- Mode B menampilkan pemeriksaan kesiapan dan secara sengaja tidak menjalankan simulasi jika arsip historis point-in-time untuk seluruh pilar belum tersedia.
- Pemilihan pasar BEI/AS tetap tersedia.

## Batasan penting
Ini adalah fondasi UI dan pengamanan metodologi untuk perbandingan A/B, BUKAN implementasi backtest 8 pilar penuh. Source v0.7.0 belum memiliki arsip historis point-in-time untuk fundamental, berita, foreign flow/market flow, indeks dan sektor, makro, serta corporate action. Menggunakan data terkini untuk mensimulasikan masa lalu akan menimbulkan look-ahead bias; karena itu mode 8 Pilar sengaja tidak menghasilkan angka palsu.

## Spesifikasi tahap integrasi berikutnya
1. Bangun dataset historis bertanggal-tersedia (point-in-time) untuk tiap pasar.
2. Simpan metadata sumber, timestamp publikasi/availability, cakupan, dan missingness.
3. Gunakan ticker universe historis termasuk saham delisting bila tersedia.
4. Buat satu kontrak scoring 8 pilar yang dipakai Screener live dan rekonstruksi Screener historis.
5. Jalankan A dan B pada ticker, tanggal, biaya, aturan entry/exit, serta universe yang sama.
6. Tambahkan TP1/TP2/TP3/SL dari Screener, fee, pajak, spread, slippage, fraksi harga, suspensi, corporate action, dan kalender pasar.
7. Pisahkan in-sample, validation, dan out-of-sample; lakukan walk-forward.
8. Laporkan Win Rate, expectancy, profit factor, average win/loss, max drawdown, return kumulatif/CAGR yang tepat, jumlah transaksi, coverage tiap pilar, serta hasil per tahun dan sektor.

## Kebutuhan data per pasar
### BEI
- OHLCV harian historis dan corporate-action-adjusted data.
- Laporan keuangan beserta tanggal publikasi dan nilai yang berlaku saat itu.
- Berita bertanggal publikasi.
- Foreign buy/sell historis.
- IHSG dan indeks sektor historis.
- BI Rate, inflasi, kurs, dan data makro bertanggal rilis.
- Kalender perdagangan, suspensi, delisting, rights issue, dividen, split.

### AS
- OHLCV historis adjusted/unadjusted dengan dividen dan split yang dapat direkonsiliasi.
- Fundamental point-in-time (filing/earnings release timestamps).
- Berita bertanggal publikasi.
- Market/ETF/institutional flow sesuai definisi dan ketersediaan historis.
- S&P 500, Nasdaq, sektor/industry benchmark.
- Fed funds, CPI, NFP, Treasury yields, DXY dengan tanggal rilis.
- Delisting, merger, split, dividen, buyback, offering, kalender bursa.

## Update ke repository
Backup repository. Ekstrak ZIP. Replace folder `lib/`, `pubspec.yaml`, dan `license/devices.json`; pertahankan workflow GitHub Actions, scripts, data, assets, dan GitHub Secrets yang tidak ada di paket ini. Jalankan `flutter pub get`, `flutter analyze`, dan build APK release.

## Status verifikasi
ZIP integrity dapat diperiksa dengan unzip test. Flutter analyze/build belum dijalankan di lingkungan pembuatan paket; validasi build wajib dilakukan melalui GitHub Actions atau Flutter SDK.
