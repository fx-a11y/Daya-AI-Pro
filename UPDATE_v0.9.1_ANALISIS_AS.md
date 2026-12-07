# UPDATE v0.9.1 — Analisis AS di menu Analisis

Menu Analisis Saham sekarang mendukung dua pasar:
- BEI: mesin adaptif yang sudah ada, tidak diubah.
- AS: aturan teknikal lama dipertahankan.

Aturan AS:
- Harga penutupan > EMA20
- EMA20 > EMA50 > EMA200
- RSI14 antara 50 dan 70
- Minimal 220 candle valid
- ATR14 dipakai untuk level referensi: SL 1,5 ATR; TP1 3 ATR; TP2 4,5 ATR; TP3 6 ATR.

Ticker contoh: AAPL, MSFT, NVDA, BRK-B.

Sumber data AS:
Yahoo Finance chart endpoint, interval 1 hari, rentang hingga 5 tahun.
Data dapat tertunda, dibatasi, atau tidak tersedia untuk ticker tertentu.

Penting:
- Screening dan Backtest BEI tidak diubah.
- Backtest AS tidak diubah.
- Fitur baru hanya menambahkan analisis ticker AS satu per satu pada tab Analisis.
- Tidak ada data fundamental/berita/arus dana AS baru yang ditambahkan pada update ini.
- ZIP berisi source code, bukan APK.
- Build belum diklaim berhasil; perlu diverifikasi melalui GitHub Actions.
