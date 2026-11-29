# Rancangan Implementasi Backtest 8 Pilar — BEI dan AS

## Perbandingan yang dituju
- A: Technical Baseline.
- B: Full 8 Pillars.
- Kedua strategi memakai ticker universe, tanggal sinyal, biaya, dan eksekusi yang sama.

## Kontrak data minimum
Setiap observasi harus memiliki: `symbol`, `market`, `field`, `value`, `event_time`, `available_at`, `source`, `quality`, `currency`, `adjustment_basis`. Backtest pada tanggal T hanya boleh membaca record dengan `available_at <= T`.

## Skor
Bobot awal konfigurasi (bukan bobot tervalidasi): Teknikal 20%, Fundamental 20%, Berita 10%, Flow 10%, Indeks 10%, Sektor 10%, Makro 10%, Corporate Action 10%. Nilai pilar yang hilang harus ditandai N/A; tampilkan coverage dan jangan diam-diam menganggap missing sebagai nol atau positif. Skor gabungan tidak layak diterbitkan jika coverage di bawah ambang yang ditentukan dan diuji.

## BEI
Teknikal OHLCV; fundamental laporan keuangan point-in-time; berita emiten; foreign buy/sell; IHSG dan indeks sektor; BI Rate/inflasi/kurs; corporate action, suspensi, delisting dan kalender BEI.

## AS
Teknikal OHLCV; fundamental filings/earnings point-in-time; berita; definisi flow yang eksplisit (mis. ETF/institutional, bukan menyamakan dengan foreign flow BEI); S&P 500/Nasdaq dan sektor; Fed/CPI/NFP/yield/DXY; corporate action, delisting, merger dan kalender bursa.

## Simulasi
Sinyal setelah candle selesai; entry hanya pada candle berikutnya atau saat zona entry tersentuh sesuai aturan; jangan isi harga yang tidak mungkin dieksekusi. Simulasikan TP1/TP2/TP3/SL, posisi bersamaan, gap, suspensi, biaya, pajak, spread, slippage, fraksi harga dan mata uang. Jika urutan TP/SL tidak diketahui dalam candle yang sama, pakai asumsi konservatif atau data timeframe lebih rendah.

## Evaluasi
Walk-forward dan out-of-sample; hindari survivorship dan look-ahead bias; laporkan Win Rate, expectancy, PF, average win/loss, max drawdown, return portofolio, coverage data, serta hasil per tahun/sektor. Win rate bukan probabilitas pasti trade berikutnya.
