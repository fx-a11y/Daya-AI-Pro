import 'dart:convert';
import 'dart:math';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const DayaAiApp());

const bg = Color(0xFF06111D), panel = Color(0xFF0D2030), panel2 = Color(0xFF102A3D);
const teal = Color(0xFF16D6B0), muted = Color(0xFF8FA8B9), green = Color(0xFF25D69A);
const amber = Color(0xFFFFBD4A), red = Color(0xFFFF667A);

class DayaAiApp extends StatelessWidget {
  const DayaAiApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Daya AI Pro', debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(primary: teal, surface: panel), useMaterial3: true),
    home: const LicenseGate(),
  );
}

class ApiService {
  static const _storage = FlutterSecureStorage();
  static const _base = 'https://use.api.co.id/idx/v2';
  Future<String?> getKey() => _storage.read(key: 'api_co_id_key');
  Future<void> saveKey(String key) => _storage.write(key: 'api_co_id_key', value: key.trim());
  Future<void> clearKey() => _storage.delete(key: 'api_co_id_key');
  Future<String?> getAiKey() => _storage.read(key: 'gemini_api_key');
  Future<void> saveAiKey(String key) => _storage.write(key: 'gemini_api_key', value: key.trim());
  Future<void> clearAiKey() => _storage.delete(key: 'gemini_api_key');

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) async {
    final key = await getKey();
    if (key == null || key.trim().isEmpty) throw Exception('API Key belum diatur. Buka Lainnya > Sumber Data.');
    final uri = Uri.parse('$_base$path').replace(queryParameters: query);
    final response = await http.get(uri, headers: {'x-api-co-id': key, 'Accept': 'application/json'}).timeout(const Duration(seconds: 25));
    Map<String, dynamic> json;
    try { json = jsonDecode(response.body) as Map<String, dynamic>; }
    catch (_) { throw Exception('Respons API tidak terbaca (HTTP ${response.statusCode}).'); }
    if (response.statusCode < 200 || response.statusCode >= 300 || json['is_success'] == false) {
      throw Exception('${json['message'] ?? 'API gagal'} (HTTP ${response.statusCode}). Periksa paket, key, dan kuota.');
    }
    return json;
  }

  Future<List<Map<String, dynamic>>> instruments() async {
    final json = await get('/instruments', query: {'index': 'IHSG', 'limit': '100'});
    final root = json['data'];
    final rows = root is Map ? root['data'] : null;
    if (rows is! List) return [];
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).where((e) {
      final symbol = (e['symbol'] ?? '').toString().toUpperCase();
      final board = (e['board'] ?? '').toString().toLowerCase();
      return RegExp(r'^[A-Z]{4}$').hasMatch(symbol) && !board.contains('etf');
    }).toList();
  }

  Future<List<Map<String, dynamic>>> daily(String symbol) async {
    final json = await get('/chart/daily/$symbol', query: {'timeframe': '1d', 'order': 'asc'});
    final root = json['data'];
    final rows = root is Map ? root['data'] : null;
    if (rows is! List) return [];
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  // Fundamental BEI: rasio dan key statistics satu emiten.
  // Endpoint tersedia mulai paket Starter pada API IDX api.co.id.
  Future<Map<String, dynamic>> keyStats(String symbol) async {
    final json = await get('/keystats/${Uri.encodeComponent(symbol)}');
    final root = json['data'];
    if (root is Map) {
      final nested = root['data'];
      if (nested is Map) {
        final result = Map<String, dynamic>.from(nested);
        if (root['meta'] is Map) result['meta'] = root['meta'];
        return result;
      }
      return Map<String, dynamic>.from(root);
    }
    return <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> news() async {
    final json = await get('/news');
    final root = json['data']; final rows = root is Map ? root['data'] : null;
    if (rows is! List) return [];
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }
}


class USMarketService {
  // File ini diperbarui otomatis oleh GitHub Actions setelah sesi pasar AS.
  static const dataUrl =
      'https://raw.githubusercontent.com/fx-a11y/Daya-AI-Pro/main/data/us_stocks.json';

  Future<List<Map<String, dynamic>>> stocks() async {
    final response = await http.get(Uri.parse(dataUrl))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception('Data saham AS belum tersedia (HTTP ${response.statusCode}). '
          'Jalankan workflow GitHub Actions terlebih dahulu.');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map || decoded['stocks'] is! List) {
      throw Exception('Format data saham AS tidak valid.');
    }
    return (decoded['stocks'] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}

class StockAnalysis {
  final String symbol, name, signal, reason;
  final double close, changePct, score, rsi, ema20, ema50, ema200, atr, entry, entryLow, entryHigh, tp1, tp2, tp3, sl, rr1, rr2, rr3;
  final double volume, avgVolume20, rvol;
  final String trendReason, momentumReason, riskReason, antiChaseReason;
  final bool antiChase;
  final int bars;
  final DateTime? signalDate, validUntil;
  StockAnalysis({required this.symbol, required this.name, required this.signal, required this.reason,
    required this.close, required this.changePct, required this.score, required this.rsi,
    required this.ema20, required this.ema50, required this.ema200, required this.atr,
    required this.volume, required this.avgVolume20, required this.rvol,
    required this.entry, required this.entryLow, required this.entryHigh, required this.tp1, required this.tp2, required this.tp3, required this.sl, required this.rr1, required this.rr2, required this.rr3, required this.trendReason, required this.momentumReason, required this.riskReason, required this.antiChase, required this.antiChaseReason, required this.bars, required this.signalDate, required this.validUntil});
}

String compactNum(double n) {
  if (n >= 1000000000) return '${(n/1000000000).toStringAsFixed(1)}B';
  if (n >= 1000000) return '${(n/1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n/1000).toStringAsFixed(1)}K';
  return n.toStringAsFixed(0);
}
double numVal(dynamic value) => double.tryParse((value ?? '').toString().replaceAll(',', '')) ?? 0;
double ema(List<double> values, int period) {
  if (values.length < period) return 0;
  final k = 2 / (period + 1); double result = values.take(period).reduce((a,b) => a+b) / period;
  for (final v in values.skip(period)) { result = v * k + result * (1-k); }
  return result;
}
// RSI Wilder: seed dengan rata-rata 14 perubahan pertama, lalu smoothing Wilder.
double rsiWilder(List<double> values, [int period = 14]) {
  if (values.length <= period) return 50;
  double gain = 0, loss = 0;
  for (int i = 1; i <= period; i++) {
    final d = values[i] - values[i - 1];
    if (d > 0) gain += d; else loss -= d;
  }
  gain /= period; loss /= period;
  for (int i = period + 1; i < values.length; i++) {
    final d = values[i] - values[i - 1];
    gain = (gain * (period - 1) + (d > 0 ? d : 0)) / period;
    loss = (loss * (period - 1) + (d < 0 ? -d : 0)) / period;
  }
  if (loss == 0) return gain == 0 ? 50 : 100;
  if (gain == 0) return 0;
  final rs = gain / loss;
  return 100 - (100 / (1 + rs));
}

double atrWilder(List<Map<String,dynamic>> bars, [int period = 14]) {
  if (bars.length <= period) return 0;
  final tr = <double>[];
  for (int i = 1; i < bars.length; i++) {
    final h = numVal(bars[i]['high']), l = numVal(bars[i]['low']);
    final prev = numVal(bars[i - 1]['close']);
    if (h <= 0 || l <= 0 || prev <= 0) continue;
    tr.add(max(h - l, max((h - prev).abs(), (l - prev).abs())).toDouble());
  }
  if (tr.length < period) return 0;
  var value = tr.take(period).reduce((a,b) => a+b) / period;
  for (final next in tr.skip(period)) {
    value = ((value * (period - 1)) + next) / period;
  }
  return value;
}
DateTime? _barDate(Map<String, dynamic> bar) {
  for (final key in ['date', 'datetime', 'trading_date', 'timestamp', 'time']) {
    final value = bar[key];
    if (value == null) continue;
    if (value is num) {
      final raw = value.toInt();
      final millis = raw.abs() < 100000000000 ? raw * 1000 : raw;
      try { return DateTime.fromMillisecondsSinceEpoch(millis).toLocal(); } catch (_) {}
    }
    final parsed = DateTime.tryParse(value.toString());
    if (parsed != null) return parsed.toLocal();
  }
  return null;
}

DateTime _addWeekdays(DateTime date, int days) {
  var result = DateTime(date.year, date.month, date.day);
  var added = 0;
  while (added < days) {
    result = result.add(const Duration(days: 1));
    if (result.weekday != DateTime.saturday && result.weekday != DateTime.sunday) added++;
  }
  return result;
}

class BeiTechnicalSignal {
  final bool valid, setup;
  final String strategy, reason;
  final double close, ema20, ema50, ema200, rsi14, atr14, volume, avgVolume20, rvol, score;
  final DateTime? date;
  const BeiTechnicalSignal({required this.valid, required this.setup, required this.strategy,
    required this.reason, required this.close, required this.ema20, required this.ema50,
    required this.ema200, required this.rsi14, required this.atr14, required this.volume,
    required this.avgVolume20, required this.rvol, required this.score, required this.date});
}

// Mesin teknikal BEI bersama untuk Screener dan Backtest. Hanya memakai candle
// yang diberikan; Backtest mengirim prefix historis sampai tanggal sinyal.
BeiTechnicalSignal evaluateBeiTechnical(List<Map<String,dynamic>> source) {
  final bars = source.map((b) => {
    'open': numVal(b['open'] ?? b['o']), 'high': numVal(b['high'] ?? b['h']),
    'low': numVal(b['low'] ?? b['l']), 'close': numVal(b['close'] ?? b['c']),
    'volume': numVal(b['volume'] ?? b['vol']), 'date': _barDate(b),
  }).where((b) {
    final o=b['open'] as double, h=b['high'] as double, l=b['low'] as double, c=b['close'] as double;
    return o>0 && h>0 && l>0 && c>0 && h>=l && h>=o && h>=c && l<=o && l<=c;
  }).toList();
  final closes=bars.map((b)=>b['close'] as double).toList();
  final close=closes.isEmpty?0.0:closes.last;
  final e20=ema(closes,20), e50=ema(closes,50), e200=ema(closes,200), strength=rsiWilder(closes);
  final atr=atrWilder(bars);
  final volume=bars.isEmpty?0.0:bars.last['volume'] as double;
  final prior=bars.length>=21?bars.skip(bars.length-21).take(20).map((b)=>b['volume'] as double).where((v)=>v>0).toList():<double>[];
  final avgVol=prior.isEmpty?0.0:prior.reduce((a,b)=>a+b)/prior.length;
  final rvol=avgVol>0&&volume>0?volume/avgVol:0.0;
  final valid=bars.length>=50 && close>0 && atr>0 && e20>0 && e50>0;
  if(!valid) return BeiTechnicalSignal(valid:false,setup:false,strategy:'DATA KURANG',reason:'Minimal 50 candle valid dan ATR14 diperlukan; EMA200 bersifat konfirmasi tambahan.',close:close,ema20:e20,ema50:e50,ema200:e200,rsi14:strength,atr14:atr,volume:volume,avgVolume20:avgVol,rvol:rvol,score:0,date:bars.isEmpty?null:bars.last['date'] as DateTime?);

  final priorHigh=bars.length>=21?bars.skip(bars.length-21).take(20).map((b)=>b['high'] as double).reduce((a,b)=>a>b?a:b):0.0;
  final trend=e20>e50 && close>e50;
  final breakout=priorHigh>0 && close>priorHigh && rvol>=1.3 && strength>=52 && strength<=78;
  final trendSetup=trend && close>e20 && strength>=48 && strength<=74;
  final pullback=trend && close>=e50 && close<=e20+0.25*atr && (e20-close).abs()<=0.85*atr && strength>=40 && strength<=62;
  final momentum=close>e20 && strength>=55 && strength<=78 && rvol>=1.2 && bars.length>=6 && close/(bars[bars.length-6]['close'] as double)-1>=0.035;
  String strategy='WAIT', reason='Belum ada pola adaptif yang memenuhi syarat.';
  bool setup=false;
  final previousClose=closes.length>1?closes[closes.length-2]:close;
  final dailyChange=previousClose>0?(close-previousClose)/previousClose*100:0.0;
  final overextended=atr>0&&e20>0&&close>e20&&(close-e20)>=1.8*atr;
  final antiChase=dailyChange>=15||overextended||strength>=82;
  if(breakout){strategy='BREAKOUT';setup=true;reason='Penutupan menembus tertinggi 20 candle sebelumnya dengan RVOL minimal 1,3 dan RSI terkonfirmasi.';}
  else if(pullback){strategy='PULLBACK';setup=true;reason='Tren EMA20 di atas EMA50; harga sedang menguji area EMA20/EMA50 dengan RSI pemulihan.';}
  else if(trendSetup){strategy='TREND';setup=true;reason='Harga di atas EMA20 dan EMA50, EMA20 di atas EMA50, momentum RSI mendukung.';}
  else if(momentum){strategy='MOMENTUM';setup=true;reason='Harga menguat di atas EMA20 dengan kenaikan 5 candle, RVOL, dan RSI mendukung.';}
  if(antiChase&&setup){setup=false;strategy='WAIT';reason='NO TRADE: harga terlalu melonjak atau terlalu jauh dari EMA20 dibanding ATR.';}
  double score=0;
  if(close>e20)score+=15; if(e20>e50)score+=20; if(e200>0&&close>e200)score+=10;
  if(strength>=48&&strength<=70)score+=15; else if(strength>70&&strength<=78)score+=8;
  if(rvol>=1.5)score+=20; else if(rvol>=1.2)score+=15; else if(rvol>=0.8)score+=8;
  if(breakout)score+=20; else if(setup)score+=15;
  return BeiTechnicalSignal(valid:true,setup:setup,strategy:strategy,reason:reason,close:close,ema20:e20,ema50:e50,ema200:e200,rsi14:strength,atr14:atr,volume:volume,avgVolume20:avgVol,rvol:rvol,score:score.clamp(0,100).toDouble(),date:bars.last['date'] as DateTime?);
}

StockAnalysis analyzeDaily(Map<String,dynamic> instrument, List<Map<String,dynamic>> bars) {
  final s=evaluateBeiTechnical(bars);
  final close=s.close>0?s.close:numVal(instrument['last']);
  final valid=s.valid;
  // Level referensi Screening dihitung dengan rumus yang sama seperti Backtest.
  // Harga entry aktual Backtest tetap OPEN candle berikutnya.
  final entry=valid?close:0.0;
  final entryLow=entry, entryHigh=entry;
  final sl=valid?entry-1.5*s.atr14:0.0;
  final risk=valid?entry-sl:0.0;
  final tp1=valid?entry+3.0*s.atr14:0.0;
  final tp2=valid?entry+4.5*s.atr14:0.0;
  final tp3=valid?entry+6.0*s.atr14:0.0;
  final change=numVal(instrument['change_pct']);
  String antiChaseReason='';
  if(change>=15)antiChaseReason='Kenaikan harian >=15%; hindari mengejar harga.';
  else if(s.atr14>0&&s.ema20>0&&close>s.ema20&&close-s.ema20>=1.8*s.atr14)antiChaseReason='Harga terlalu jauh dari EMA20 dibanding ATR14; tunggu pullback.';
  else if(s.rsi14>=82)antiChaseReason='RSI14 >=82; risiko jenuh beli sangat tinggi.';
  final antiChase=antiChaseReason.isNotEmpty;
  final setup=valid&&s.setup&&!antiChase;
  final signal=!valid?'DATA KURANG':antiChase?'NO TRADE':setup?'BUY SETUP':'WAIT';
  final trendReason=valid?'Metode ${s.strategy}: ${s.reason}':'Riwayat valid minimal 50 candle belum tersedia.';
  final momentumReason=valid?'RSI14 ${s.rsi14.toStringAsFixed(1)} • RVOL ${s.rvol.toStringAsFixed(2)}.':'Indikator belum dapat dihitung dengan andal.';
  final riskReason=valid?'ATR14 ${s.atr14.toStringAsFixed(2)}; level risiko memakai ATR dan zona entry referensi.':'Data belum cukup untuk menghitung risiko.';
  final date=s.date;
  return StockAnalysis(symbol:(instrument['symbol']??'').toString(),name:(instrument['name']??'').toString(),signal:signal,
    reason:!valid?trendReason:antiChase?antiChaseReason:'${s.strategy}: ${s.reason}',close:close,changePct:change,score:s.score,rsi:s.rsi14,
    ema20:s.ema20,ema50:s.ema50,ema200:s.ema200,atr:s.atr14,volume:s.volume,avgVolume20:s.avgVolume20,rvol:s.rvol,
    entry:entry,entryLow:entryLow,entryHigh:entryHigh,tp1:tp1,tp2:tp2,tp3:tp3,sl:sl,
    rr1:risk>0?(tp1-entry)/risk:0,rr2:risk>0?(tp2-entry)/risk:0,rr3:risk>0?(tp3-entry)/risk:0,
    trendReason:trendReason,momentumReason:momentumReason,riskReason:riskReason,antiChase:antiChase,
    antiChaseReason:antiChaseReason,bars:bars.length,signalDate:date,validUntil:date==null?null:_addWeekdays(date,5));
}


// Analisis teknikal saham AS: mempertahankan aturan lama yang juga dipakai
// Backtest AS (EMA20 > EMA50 > EMA200, harga di atas EMA20, RSI 50-70).
StockAnalysis analyzeUsDaily(String symbol, List<Map<String,dynamic>> bars) {
  final clean = bars.map((b) => {
    'open': numVal(b['open']),
    'high': numVal(b['high']),
    'low': numVal(b['low']),
    'close': numVal(b['close']),
    'volume': numVal(b['volume']),
    'date': _barDate(b),
  }).where((b) {
    final o=b['open'] as double, h=b['high'] as double;
    final l=b['low'] as double, c=b['close'] as double;
return o>0 && h>0 && l>0 && c>0 && h>=l && h>=o && h>=c && l<=o && l<=c;
  }).toList();

  if (clean.length < 220) {
    throw Exception('Data AS hanya ${clean.length} candle valid. Minimal 220 candle harian diperlukan untuk EMA200.');
  }

  final closes=clean.map((b)=>b['close'] as double).toList();
  final close=closes.last;
  final e20=ema(closes,20), e50=ema(closes,50), e200=ema(closes,200);
  final strength=rsiWilder(closes);
  final atr=atrWilder(clean);
  final volume=clean.last['volume'] as double;
  final volumeSlice=clean.skip(max(0,clean.length-20)).map((b)=>b['volume'] as double).where((v)=>v>0).toList();
  final avgVolume=volumeSlice.isEmpty?0.0:volumeSlice.reduce((a,b)=>a+b)/volumeSlice.length;
  final rvol=avgVolume>0?volume/avgVolume:0.0;
  final setup=close>e20 && e20>e50 && e50>e200 && strength>=50 && strength<=70;
  final previous=closes.length>1?closes[closes.length-2]:close;
  final change=previous>0?(close-previous)/previous*100:0.0;
  final entry=setup?close:0.0;
  final sl=setup?entry-1.5*atr:0.0;
  final tp1=setup?entry+3*atr:0.0;
  final score=(
    (close>e20?20:0)+(e20>e50?20:0)+(e50>e200?20:0)+
    (strength>=50&&strength<=70?20:strength>70?8:0)+
    (rvol>=1.5?20:rvol>=1?10:0)
  ).toDouble();
  final date=clean.last['date'] as DateTime?;
  final reason=setup
      ? 'Metode teknikal AS lama terpenuhi: harga > EMA20 > EMA50 > EMA200 dan RSI14 berada pada 50–70.'
      : 'Belum memenuhi seluruh aturan teknikal AS lama. Tidak ada sinyal BUY SETUP.';
  return StockAnalysis(
    symbol:symbol, name:symbol, signal:setup?'BUY SETUP':'WAIT',
    reason:reason, close:close, changePct:change, score:score, rsi:strength,
    ema20:e20, ema50:e50, ema200:e200, atr:atr, volume:volume,
    avgVolume20:avgVolume, rvol:rvol, entry:entry, entryLow:entry,
    entryHigh:entry, tp1:tp1, tp2:setup?entry+4.5*atr:0,
    tp3:setup?entry+6*atr:0, sl:sl,
    rr1:setup?2:0, rr2:setup?3:0, rr3:setup?4:0,
    trendReason:reason,
    momentumReason:'RSI14 ${strength.toStringAsFixed(1)} • RVOL ${rvol.toStringAsFixed(2)}x.',
    riskReason:'ATR14 \$${atr.toStringAsFixed(2)}; acuan SL 1,5 ATR dan TP1 3 ATR.',
    antiChase:false, antiChaseReason:'', bars:clean.length,
    signalDate:date, validUntil:date==null?null:_addWeekdays(date,5),
  );
}

class GeminiService {
  static const _storage = FlutterSecureStorage();
  Future<String?> getKey() => _storage.read(key: 'gemini_api_key');
  Future<void> saveKey(String key) => _storage.write(key: 'gemini_api_key', value: key.trim());
  Future<void> clearKey() => _storage.delete(key: 'gemini_api_key');

  Future<String> summarize(List<StockAnalysis> candidates) async {
    final key = await getKey();
    if (key == null || key.isEmpty) throw Exception('Gemini API Key belum diatur. Buka Lainnya > API AI.');
    final payload = candidates.map((s) => {
      'ticker': s.symbol, 'score': s.score.round(), 'close': s.close,
      'rsi14': double.parse(s.rsi.toStringAsFixed(1)), 'ema20': s.ema20,
      'ema50': s.ema50, 'ema200': s.ema200, 'atr14': s.atr,
      'entry_reference': s.entry, 'stop_reference': s.sl,
      'target1_reference': s.tp1, 'target2_reference': s.tp2, 'target3_reference': s.tp3,
      'stop_distance': s.entry - s.sl, 'rr_tp1': s.rr1, 'rr_tp2': s.rr2, 'rr_tp3': s.rr3,
      'reason': s.reason, 'trend_reason': s.trendReason, 'momentum_reason': s.momentumReason, 'risk_reason': s.riskReason,
      'technical_status': s.signal, 'bars': s.bars,
    }).toList();
    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent');
    final response = await http.post(uri, headers: {'Content-Type':'application/json','x-goog-api-key':key}, body: jsonEncode({
      'contents':[{'parts':[{'text':'Kamu adalah analis teknikal saham BEI untuk mode SWING. Untuk SETIAP saham, jelaskan secara terstruktur: (1) keputusan SETUP POTENSIAL/WAIT/DATA KURANG, (2) alasan tren berdasarkan posisi harga terhadap EMA20/50/200, (3) alasan momentum berdasarkan RSI14, (4) level entry referensi dari penutupan terakhir, (5) TP1, TP2, TP3, (6) stop loss, (7) rasio risk/reward tiap target, (8) risiko dan kondisi yang membatalkan skenario. Jangan pernah mengarang data, indikator, berita, fundamental, volume, atau harga yang tidak disediakan. Jika metrik tidak tersedia, tulis tidak tersedia. Jangan menyebut BUY pasti. Entry/TP/SL hanyalah level perencanaan berbasis candle harian dan ATR, bukan harga real-time. Money management tanpa input modal: panduan risiko 1% per transaksi, batas rugi harian 2%, maksimal 3 posisi bersamaan. Break-even dipertimbangkan setelah TP1; trailing stop mengikuti swing low harian atau ATR. Jelaskan bahwa aplikasi belum memantau saldo/posisi broker sehingga batas ini harus diterapkan manual. Sertakan alasan mengapa kandidat layak atau tidak layak dipantau. Data: ${jsonEncode(payload)}'}]}],
      'generationConfig': {'temperature':0.2, 'maxOutputTokens':3500}
    })).timeout(const Duration(seconds:35));
    final body = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final msg = body is Map ? (body['error']?['message'] ?? 'Permintaan Gemini gagal') : 'Permintaan Gemini gagal';
      throw Exception(msg.toString());
    }
    final text = body['candidates']?[0]?['content']?['parts']?[0]?['text'];
    if (text == null) throw Exception('Gemini tidak mengembalikan ringkasan.');
    return text.toString();
  }
}



// Remote license control. The public GitHub JSON is a read-only allowlist;
// write access to the repository is the admin control plane.
class DeviceLicenseService {
  static const _storage = FlutterSecureStorage();
  static const _configUrl =
      'https://raw.githubusercontent.com/fx-a11y/Daya-AI-Pro/main/license/devices.json';
  static const _deviceIdKey = 'daya_device_id_v1';
  static const _lastActiveKey = 'daya_license_last_active_v1';
  static const _lastCheckKey = 'daya_license_last_check_v1';
  static const _gracePeriod = Duration(hours: 24);

  Future<String> deviceId() async {
    final existing = await _storage.read(key: _deviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final random = Random.secure();
    final id = List<int>.generate(16, (_) => random.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    await _storage.write(key: _deviceIdKey, value: id);
    return id;
  }

  Future<DeviceLicenseResult> check() async {
    final id = await deviceId();
    try {
      final response = await http.get(Uri.parse(_configUrl), headers: {
        'Accept': 'application/json',
        'Cache-Control': 'no-cache',
      }).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw Exception('Konfigurasi lisensi tidak dapat dibaca (HTTP ${response.statusCode}).');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['maxDevices'] != 5 || decoded['devices'] is! List) {
        throw Exception('Format konfigurasi lisensi tidak valid.');
      }
      final devices = (decoded['devices'] as List).whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e)).toList();
      if (devices.length > 5) throw Exception('Konfigurasi melebihi batas 5 perangkat.');
      final ids = devices.map((e) => (e['id'] ?? '').toString()).toList();
      if (ids.any((e) => e.isEmpty) || ids.toSet().length != ids.length) {
        throw Exception('Daftar perangkat memiliki ID kosong atau duplikat.');
      }
      final matches = devices.where((e) => e['id'].toString() == id).toList();
      final match = matches.isEmpty ? null : matches.first;
      final now = DateTime.now().millisecondsSinceEpoch;
      await _storage.write(key: _lastCheckKey, value: now.toString());
      if (match == null) {
        await _storage.delete(key: _lastActiveKey);
        return DeviceLicenseResult(id, DeviceLicenseState.pending,
            'Perangkat ini belum didaftarkan oleh admin. Tambahkan Device ID ke license/devices.json di GitHub.');
      }
      final status = (match['status'] ?? '').toString().toUpperCase();
      if (status != 'ACTIVE') {
        await _storage.delete(key: _lastActiveKey);
        return DeviceLicenseResult(id, DeviceLicenseState.blocked,
            'Akses perangkat ini telah dinonaktifkan oleh admin.');
      }
      await _storage.write(key: _lastActiveKey, value: now.toString());
      return DeviceLicenseResult(id, DeviceLicenseState.active, 'Lisensi perangkat aktif.');
    } catch (e) {
      final lastActive = int.tryParse(await _storage.read(key: _lastActiveKey) ?? '');
      final now = DateTime.now().millisecondsSinceEpoch;
      if (lastActive != null && now >= lastActive &&
          now - lastActive <= _gracePeriod.inMilliseconds) {
        return DeviceLicenseResult(id, DeviceLicenseState.active,
            'Server lisensi sementara tidak terjangkau. Akses memakai izin terakhir selama masa toleransi offline 24 jam.');
      }
      return DeviceLicenseResult(id, DeviceLicenseState.error,
          '${e.toString().replaceFirst('Exception: ', '')} Sambungkan internet lalu coba lagi.');
    }
  }
}

enum DeviceLicenseState { checking, active, pending, blocked, error }

class DeviceLicenseResult {
  final String deviceId;
  final DeviceLicenseState state;
  final String message;
  const DeviceLicenseResult(this.deviceId, this.state, this.message);
}

class LicenseGate extends StatefulWidget {
  const LicenseGate({super.key});
  @override State<LicenseGate> createState() => _LicenseGateState();
}

class _LicenseGateState extends State<LicenseGate> {
  final service = DeviceLicenseService();
  DeviceLicenseResult? result;
  Timer? timer;
  bool loading = true;

  @override void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(minutes: 5), (_) => refresh());
  }

  Future<void> refresh() async {
    if (loading && result != null) return;
    if (mounted) setState(() => loading = true);
    final value = await service.check();
    if (!mounted) return;
    setState(() { result = value; loading = false; });
  }

  @override void dispose() { timer?.cancel(); super.dispose(); }

  @override Widget build(BuildContext context) {
    final r = result;
    if (r?.state == DeviceLicenseState.active) return const MainShell();
    final title = r == null || r.state == DeviceLicenseState.checking
        ? 'Memeriksa lisensi' : r.state == DeviceLicenseState.pending
        ? 'Perangkat belum terdaftar' : r.state == DeviceLicenseState.blocked
        ? 'Akses perangkat dinonaktifkan' : 'Lisensi belum dapat diverifikasi';
    final color = r?.state == DeviceLicenseState.blocked ? red : amber;
    return Scaffold(
      body: SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(24), child: _panel(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const BrandHeader(), const SizedBox(height: 24),
            Icon(r?.state == DeviceLicenseState.blocked ? Icons.phonelink_lock : Icons.verified_user_outlined,
                color: color, size: 42),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(r?.message ?? 'Menghubungkan ke server lisensi Daya AI Pro...',
                style: const TextStyle(color: Colors.white70, height: 1.5)),
            const SizedBox(height: 18),
            const Text('DEVICE ID', style: TextStyle(color: teal, fontWeight: FontWeight.w900, fontSize: 11)),
            const SizedBox(height: 6),
            SelectableText(r?.deviceId ?? 'Menyiapkan ID...',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: OutlinedButton.icon(
              onPressed: r == null ? null : () {
                Clipboard.setData(ClipboardData(text: r.deviceId));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Device ID disalin.')));
              }, icon: const Icon(Icons.copy), label: const Text('Salin Device ID'))),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: loading ? null : refresh,
              icon: loading ? const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.refresh),
              label: Text(loading ? 'Memeriksa...' : 'Periksa kembali lisensi'))),
            const SizedBox(height: 12),
            const Text('Admin mengelola maksimal 5 perangkat melalui file license/devices.json di repository GitHub. Setelah Device ID didaftarkan dengan status ACTIVE, tekan Periksa kembali lisensi.',
                style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
          ])),
      ))),
    );
  }
}

class MainShell extends StatefulWidget { const MainShell({super.key}); @override State<MainShell> createState()=>_MainShellState(); }
class _MainShellState extends State<MainShell> {
  int selected=0;
  @override Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: IndexedStack(index:selected, children: const [DashboardPage(), ScreenerPage(), BacktestPage(), AnalysisPage(), AlertsPage(), MorePage()])),
    bottomNavigationBar: NavigationBar(selectedIndex:selected, onDestinationSelected:(i)=>setState(()=>selected=i), backgroundColor:const Color(0xFF081824), indicatorColor:teal.withOpacity(.16),
      destinations: const [NavigationDestination(icon:Icon(Icons.home_outlined),label:'Beranda'),NavigationDestination(icon:Icon(Icons.manage_search),label:'Screener'),NavigationDestination(icon:Icon(Icons.history),label:'Backtest'),NavigationDestination(icon:Icon(Icons.auto_awesome_outlined),label:'Analisis'),NavigationDestination(icon:Icon(Icons.notifications_none),label:'Berita'),NavigationDestination(icon:Icon(Icons.grid_view_rounded),label:'Lainnya')]),
  );
}


// Backtest historis: sinyal dihitung hanya dari candle yang sudah selesai,
// entry pada OPEN candle berikutnya untuk menghindari look-ahead bias.
class BacktestTrade {
  final double entry, exit, pnlPct;
  final String result;
  final DateTime? entryDate;
  BacktestTrade(this.entry,this.exit,this.pnlPct,this.result,this.entryDate);
}
class BacktestResult {
  final List<BacktestTrade> trades;
  final int wins, losses;
  final double winRate, avgReturn, totalReturn, profitFactor, maxDrawdown;
  BacktestResult(this.trades,this.wins,this.losses,this.winRate,this.avgReturn,this.totalReturn,this.profitFactor,this.maxDrawdown);
}

class BacktestEngine {
  static double _v(Map<String,dynamic> b, List<String> keys) {
    for (final k in keys) { final n=numVal(b[k]); if(n>0) return n; }
    return 0;
  }
  static List<Map<String,dynamic>> _clean(List<Map<String,dynamic>> bars) => bars.map((b)=>{
    'open':_v(b,['open','o']),'high':_v(b,['high','h']),'low':_v(b,['low','l']),
    'close':_v(b,['close','c']),'volume':_v(b,['volume','vol']),'date':_barDate(b)
  }).where((b){final o=b['open'] as double,h=b['high'] as double,l=b['low'] as double,c=b['close'] as double;return o>0&&h>0&&l>0&&c>0&&h>=l&&h>=o&&h>=c&&l<=o&&l<=c;}).toList();

  static int validCount(List<Map<String,dynamic>> bars) => _clean(bars).length;

  // BEI: sinyal menggunakan evaluator yang sama dengan Screener (evaluateBeiTechnical).
  static BacktestResult runBei(List<Map<String,dynamic>> source, {double roundTripCostPct=0}) {
    final clean=_clean(source); final trades=<BacktestTrade>[];
    if(clean.length<52)return BacktestResult(trades,0,0,0,0,0,0,0);
    for(int i=50;i<clean.length-1;i++){
      final history=clean.take(i+1).toList();
      final signal=evaluateBeiTechnical(history);
      if(!signal.valid||!signal.setup)continue;
      final entryBar=clean[i+1]; final entry=entryBar['open'] as double;
      if(entry<=0||signal.atr14<=0)continue;
      final sl=entry-1.5*signal.atr14, tp=entry+3.0*signal.atr14;
      double exit=entry;String outcome='EXPIRED';final last=min(i+15,clean.length-1);
      int exitIndex=last;
      for(int j=i+1;j<=last;j++){
        final hi=clean[j]['high'] as double,lo=clean[j]['low'] as double;
        // Gap-down di bawah SL: gunakan open yang lebih buruk. Jika SL dan TP
        // tersentuh pada candle sama, SL dianggap lebih dahulu (konservatif).
        if(lo<=sl){exit=(clean[j]['open'] as double)<sl?(clean[j]['open'] as double):sl;outcome='LOSS';exitIndex=j;break;}
        if(hi>=tp){exit=tp;outcome='WIN';exitIndex=j;break;}
        if(j==last)exit=clean[j]['close'] as double;
      }
      final pct=(exit-entry)/entry*100-roundTripCostPct;
      trades.add(BacktestTrade(entry,exit,pct,outcome,entryBar['date'] as DateTime?));
      i=exitIndex;
    }
    return _summarize(trades);
  }

  // AS: logika lama dipertahankan tanpa perubahan parameter strategi.
  static BacktestResult runUs(List<Map<String,dynamic>> bars, {double roundTripCostPct=0}) {
    final clean=bars.map((b)=>{'open':_v(b,['open','o']),'high':_v(b,['high','h']),'low':_v(b,['low','l']),'close':_v(b,['close','c']),'date':_barDate(b)}).where((b){
      final o=b['open'] as double,h=b['high'] as double,l=b['low'] as double,c=b['close'] as double;
      return h>0&&l>0&&c>0&&h>=l&&(o<=0||(h>=o&&l<=o))&&h>=c&&l<=c;
    }).toList();
    final trades=<BacktestTrade>[];
    if(clean.length<220)return BacktestResult(trades,0,0,0,0,0,0,0);
    for(int i=200;i<clean.length-1;i++){
      final closes=clean.take(i+1).map((b)=>b['close'] as double).toList();
      final c=closes.last,e20=ema(closes,20),e50=ema(closes,50),e200=ema(closes,200),r=rsiWilder(closes);
      if(!(c>e20&&e20>e50&&e50>e200&&r>=50&&r<=70))continue;
      final atr=atrWilder(clean.take(i+1).toList());if(atr<=0)continue;
      final entryBar=clean[i+1];final entry=(entryBar['open'] as double)>0?(entryBar['open'] as double):c;
      final sl=entry-1.5*atr,tp=entry+3*atr;double exit=entry;String outcome='EXPIRED';int exitIndex=min(i+20,clean.length-1);
      for(int j=i+1;j<=exitIndex;j++){
        final hi=clean[j]['high'] as double,lo=clean[j]['low'] as double,op=clean[j]['open'] as double;
        // Fill konservatif untuk gap; jika SL dan TP tersentuh pada candle sama, SL dahulu.
        if(lo<=sl){exit=op>0&&op<sl?op:sl;outcome='LOSS';exitIndex=j;break;}
        if(hi>=tp){exit=tp;outcome='WIN';exitIndex=j;break;}
        if(j==exitIndex)exit=clean[j]['close'] as double;
      }
      trades.add(BacktestTrade(entry,exit,(exit-entry)/entry*100-roundTripCostPct,outcome,entryBar['date'] as DateTime?));i=exitIndex;
    }
    return _summarize(trades);
  }
  static BacktestResult _summarize(List<BacktestTrade> trades){
    final wins=trades.where((t)=>t.pnlPct>0).length,losses=trades.where((t)=>t.pnlPct<=0).length;
    final sum=trades.fold<double>(0,(a,t)=>a+t.pnlPct);
    final equity=trades.fold<double>(1.0,(a,t)=>a*(1+t.pnlPct/100));
    final grossWin=trades.where((t)=>t.pnlPct>0).fold<double>(0,(a,t)=>a+t.pnlPct);
    final grossLoss=trades.where((t)=>t.pnlPct<0).fold<double>(0,(a,t)=>a+t.pnlPct.abs());
    var curve=1.0, peak=1.0, maxDd=0.0;
    for(final trade in trades){
      curve*=1+trade.pnlPct/100;
      if(curve>peak)peak=curve;
      if(peak>0){final dd=(peak-curve)/peak*100;if(dd>maxDd)maxDd=dd;}
    }
    return BacktestResult(trades,wins,losses,trades.isEmpty?0:wins/trades.length*100,
      trades.isEmpty?0:sum/trades.length,(equity-1)*100,
      grossLoss==0?(grossWin>0?999:0):grossWin/grossLoss,maxDd);
  }
}

class BacktestPage extends StatefulWidget { const BacktestPage({super.key}); @override State<BacktestPage> createState()=>_BacktestPageState(); }
class _BacktestPageState extends State<BacktestPage> {
  final api=ApiService(); final symbolCtrl=TextEditingController(text:'BBCA'); final costCtrl=TextEditingController(text:'0.00');
  String market='BEI'; bool loading=false; String error=''; BacktestResult? result; int barsCount=0;
  Future<List<Map<String,dynamic>>> _usHistory(String ticker) async {
    final encoded=Uri.encodeComponent(ticker.toUpperCase());
    final uri=Uri.parse('https://query1.finance.yahoo.com/v8/finance/chart/$encoded?range=5y&interval=1d&events=history');
    final res=await http.get(uri,headers:{'User-Agent':'Mozilla/5.0'}).timeout(const Duration(seconds:35));
    if(res.statusCode!=200) throw Exception('Data historis AS gagal dimuat (HTTP ${res.statusCode}).');
    final root=jsonDecode(res.body)['chart'];
    if(root is! Map || root['result'] is! List || (root['result'] as List).isEmpty) throw Exception('Ticker AS tidak ditemukan atau data historis kosong.');
    final data=(root['result'] as List).first; final quote=(data['indicators']['quote'] as List).first;
    final ts=data['timestamp'] as List; final out=<Map<String,dynamic>>[];
    for(int i=0;i<ts.length;i++) {
      final o=quote['open'][i], h=quote['high'][i], l=quote['low'][i], c=quote['close'][i];
      if(o==null||h==null||l==null||c==null) continue;
      out.add({'date':DateTime.fromMillisecondsSinceEpoch((ts[i] as num).toInt()*1000).toIso8601String(),'open':o,'high':h,'low':l,'close':c,'volume':quote['volume']?[i]??0});
    }
    return out;
  }
  Future<void> runBacktest() async {
    final ticker=symbolCtrl.text.trim().toUpperCase(); if(ticker.isEmpty)return;
    setState(() { loading=true; error=''; result=null; barsCount=0; });
    try {
      final rows=market=='BEI'?await api.daily(ticker):await _usHistory(ticker);
      final cost=double.tryParse(costCtrl.text.replaceAll(',', '.'));
      if(cost==null||cost<0||cost>20)throw Exception('Masukkan biaya total transaksi 0 sampai 20 persen dengan angka yang valid.');
      final r=market=='BEI'?BacktestEngine.runBei(rows,roundTripCostPct:cost):BacktestEngine.runUs(rows,roundTripCostPct:cost);
      final validBars=market=='BEI'?BacktestEngine.validCount(rows):rows.where((b)=>numVal(b['close'])>0&&numVal(b['high'])>0&&numVal(b['low'])>0).length;
      final minBars=market=='BEI'?52:220;
      if(mounted)setState(() { barsCount=validBars; result=r; if(validBars<minBars) error='Data hanya $validBars candle valid. Minimal $minBars candle untuk metode ${market=='BEI'?'adaptif BEI':'teknikal AS'}.'; });
    } catch(e){if(mounted)setState(()=>error=e.toString().replaceFirst('Exception: ',''));}
    finally{if(mounted)setState(()=>loading=false);}
  }
  @override void dispose(){symbolCtrl.dispose();costCtrl.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
    const PageTitle(title:'Backtest & Probability',subtitle:'Uji strategi screener pada data historis, bukan prediksi pasti'),const SizedBox(height:14),
    _panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('PILIH PASAR',style:TextStyle(color:teal,fontWeight:FontWeight.w900,fontSize:11)),const SizedBox(height:8),
      SegmentedButton<String>(segments:const [ButtonSegment(value:'BEI',label:Text('BEI')),ButtonSegment(value:'AS',label:Text('Amerika'))],selected:{market},onSelectionChanged:(v)=>setState(()=>market=v.first)),
      const SizedBox(height:12),Text(market=='BEI'?'METODE BEI: ADAPTIF (BREAKOUT • PULLBACK • TREND • MOMENTUM)':'METODE AS: TEKNIKAL LAMA (TIDAK DIUBAH)',style:const TextStyle(color:teal,fontWeight:FontWeight.w900,fontSize:11)),
      const SizedBox(height:12),TextField(controller:symbolCtrl,textCapitalization:TextCapitalization.characters,decoration:InputDecoration(labelText:market=='BEI'?'Kode saham (contoh BBCA)':'Ticker AS (contoh AAPL)',hintText:market=='BEI'?'BBCA':'AAPL',border:const OutlineInputBorder())),
      const SizedBox(height:10),TextField(controller:costCtrl,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Biaya total transaksi pulang-pergi (%)',hintText:'Contoh: isi sesuai fee + pajak + slippage broker',border:OutlineInputBorder())),
      const SizedBox(height:5),const Text('Isi biaya berdasarkan broker dan pasar yang diuji. Nilai 0 berarti hasil belum dikurangi biaya.',style:TextStyle(color:muted,fontSize:10)),
      const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:loading?null:runBacktest,icon:loading?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.play_arrow),label:Text(loading?'Menjalankan backtest...':'Jalankan backtest'))),
      const SizedBox(height:8),Text(market=='BEI'?'BEI: mesin adaptif bersama Screener. Minimal 50 candle valid; strategi dipilih dari breakout, pullback, trend, atau momentum. Entry candle berikutnya; SL 1,5 ATR; TP 3 ATR; horizon 15 candle.':'AS: aturan lama dipertahankan (EMA20 > EMA50 > EMA200, RSI 50–70; SL 1,5 ATR; TP 3 ATR; horizon 20 candle).',style:const TextStyle(color:muted,fontSize:10,height:1.5)),
    ])),
    if(error.isNotEmpty) InfoBox(error),
    if(result!=null)...[
      const SizedBox(height:12),Text('HASIL • $barsCount CANDLE HARIAN',style:const TextStyle(color:teal,fontWeight:FontWeight.w900,fontSize:11)),
      if(result!.trades.isEmpty) const InfoBox('Tidak ditemukan sinyal yang memenuhi kriteria pada rentang data ini.'),
      if(result!.trades.isNotEmpty)...[
        _panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('PROBABILITAS HISTORIS MENANG',style:TextStyle(color:muted,fontSize:10)),const SizedBox(height:5),Text('${result!.winRate.toStringAsFixed(1)}%',style:const TextStyle(fontSize:34,fontWeight:FontWeight.w900,color:teal)),Text('${result!.wins} menang • ${result!.losses} kalah • ${result!.trades.length} transaksi',style:const TextStyle(color:muted,fontSize:11))])),
        const SizedBox(height:8),Row(children:[_statBox('Expectancy','${result!.avgReturn.toStringAsFixed(2)}%'),const SizedBox(width:8),_statBox('Return majemuk','${result!.totalReturn.toStringAsFixed(2)}%'),const SizedBox(width:8),_statBox('Profit factor',result!.profitFactor>=999?'∞':result!.profitFactor.toStringAsFixed(2))]),
        const SizedBox(height:8),_statBox('Max drawdown','${result!.maxDrawdown.toStringAsFixed(2)}%'),
        const SizedBox(height:10),const Text('RIWAYAT SIMULASI',style:TextStyle(color:teal,fontWeight:FontWeight.w900,fontSize:11)),
        ...result!.trades.reversed.take(30).map((t)=>_panel(child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t.entryDate==null?'Tanggal tidak tersedia':t.entryDate!.toIso8601String().substring(0,10),style:const TextStyle(fontWeight:FontWeight.w800)),Text('Entry ${t.entry.toStringAsFixed(2)} → Exit ${t.exit.toStringAsFixed(2)}',style:const TextStyle(color:muted,fontSize:10))])),Text('${t.pnlPct>=0?'+':''}${t.pnlPct.toStringAsFixed(2)}%',style:TextStyle(color:t.pnlPct>0?green:red,fontWeight:FontWeight.w900))]))),
      ],
      const InfoBox('Win rate adalah frekuensi hasil positif pada simulasi historis untuk ticker dan aturan ini. Bukan peluang pasti transaksi berikutnya. Biaya total pulang-pergi hanya dikurangi jika kamu mengisinya. Data belum menyesuaikan suspensi, corporate action, dan survivorship bias; hasil bukan jaminan profit.'),
    ],
  ]);
}

class DashboardPage extends StatefulWidget { const DashboardPage({super.key}); @override State<DashboardPage> createState()=>_DashboardPageState(); }
class _DashboardPageState extends State<DashboardPage> {
  final api=ApiService(); bool loading=false; String message='Hubungkan API Key untuk mulai mengambil data BEI.'; List<Map<String,dynamic>> stocks=[];
  Future<void> load() async { setState(()=>loading=true); try { final data=await api.instruments(); setState(() { stocks=data; message='${data.length} instrumen diterima dari endpoint IHSG. Data harga yang tersedia adalah penutupan harian.'; }); } catch(e) { setState(()=>message=e.toString().replaceFirst('Exception: ','')); } finally { if(mounted)setState(()=>loading=false); } }
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18), children:[
    const BrandHeader(), const SizedBox(height:20),
    _panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('PASAR INDONESIA',style:TextStyle(color:muted,fontSize:11,letterSpacing:1.3)),const SizedBox(height:8),const Text('Koneksi data BEI',style:TextStyle(fontSize:23,fontWeight:FontWeight.w800)),const SizedBox(height:6),Text(message,style:const TextStyle(color:Colors.white70,fontSize:12,height:1.5)),const SizedBox(height:14),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:loading?null:load,icon:loading?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.sync),label:Text(loading?'Mengambil data...':'Uji koneksi & muat saham')))])),
    const SizedBox(height:20),const SectionTitle('Ringkasan data','API FREE'),
    Row(children:[_statBox('Instrumen',stocks.length.toString()),const SizedBox(width:8),_statBox('Intraday 5m','Terkunci'),const SizedBox(width:8),_statBox('Paket','500 hit/bln')]),
    const SizedBox(height:20),const SectionTitle('Saham dari API','Data aktual bila berhasil dimuat'),
    if(stocks.isEmpty) const InfoBox('Belum ada data yang dimuat. Tekan tombol Uji koneksi & muat saham. Tidak ada angka demo.'),
    ...stocks.take(8).map((s)=>InstrumentTile(item:s)),
    const SizedBox(height:12),const InfoBox('Catatan: paket Free tidak menyediakan quote live maupun candle intraday. Angka penutupan harian tidak boleh dianggap sebagai sinyal scalping 5 menit.'),
  ]);
}

class ScreenerPage extends StatefulWidget { const ScreenerPage({super.key}); @override State<ScreenerPage> createState()=>_ScreenerPageState(); }
class _ScreenerPageState extends State<ScreenerPage> {
  final api=ApiService(); final ai=GeminiService(); final search=TextEditingController(); final usApi=USMarketService();
  bool loading=false, aiLoading=false; String error='', aiSummary='';
  List<Map<String,dynamic>> all=[]; List<StockAnalysis> ranked=[]; List<Map<String,dynamic>> usStocks=[]; bool usLoading=false; String usError=''; int scanned=0; int total=0;
  static const int scanLimit=18; // batas aman paket Free; bukan klaim seluruh BEI

  Future<void> scanSwing() async {
    setState(()=>{loading=true,error='',aiSummary='',ranked=[]});
    try {
      final instruments=await api.instruments();
      final eligible=instruments.where((e) {
        final symbol=(e['symbol']??'').toString().toUpperCase();
        final board=(e['board']??'').toString().toLowerCase();
        final type=(e['type']??e['instrument_type']??'').toString().toLowerCase();
        return RegExp(r'^[A-Z]{4}$').hasMatch(symbol) && !board.contains('etf') && !type.contains('warrant') && !type.contains('right');
      }).toList();
      all=eligible; total=eligible.length;
      // Free tier: do not pretend we can request daily candles for every IDX issuer.
      final ordered=[...eligible]..sort((a,b)=>numVal(b['change_pct']).compareTo(numVal(a['change_pct'])));
      final batch=ordered.take(scanLimit).toList();
      final found=<StockAnalysis>[]; int done=0;
      for (final instrument in batch) {
        try {
          final symbol=(instrument['symbol']??'').toString();
          final bars=await api.daily(symbol);
          final analysis=analyzeDaily(instrument,bars);
          if (analysis.bars >= 50) found.add(analysis);
        } catch (_) { /* one symbol may lack history; continue with the next */ }
        done++;
        if (mounted) setState(()=>scanned=done);
      }
      found.sort((a,b)=>b.score.compareTo(a.score));
      if (mounted) setState(()=>ranked=found.take(10).toList());
      if (found.isEmpty) error='Data harian belum berhasil diambil untuk batch ini. Periksa API Key, endpoint, dan kuota.';
    } catch(e) { error=e.toString().replaceFirst('Exception: ',''); }
    finally { if(mounted)setState(()=>loading=false); }
  }

  Future<void> loadUsStocks() async {
    setState(() { usLoading=true; usError=''; });
    try {
      final rows=await usApi.stocks();
      rows.sort((a,b)=>numVal(b['rvol']).compareTo(numVal(a['rvol'])));
      if(mounted) setState(()=>usStocks=rows.take(100).toList());
    } catch(e) {
      if(mounted) setState(()=>usError=e.toString().replaceFirst('Exception: ',''));
    } finally {
      if(mounted) setState(()=>usLoading=false);
    }
  }

  Future<void> askAi() async {
    if (ranked.isEmpty) return;
    setState(()=>aiLoading=true);
    try { final summary=await ai.summarize(ranked); if(mounted)setState(()=>aiSummary=summary); }
    catch(e){if(mounted)setState(()=>aiSummary=e.toString().replaceFirst('Exception: ',''));}
    finally{if(mounted)setState(()=>aiLoading=false);}
  }
  @override void dispose(){search.dispose();super.dispose();}
  @override Widget build(BuildContext context) {
    final q=search.text.toUpperCase();
    final rows=all.where((e)=>(e['symbol']??'').toString().contains(q)||(e['name']??'').toString().toUpperCase().contains(q)).toList();
    return ListView(padding:const EdgeInsets.all(18),children:[
      const PageTitle(title:'AI Screener • Swing',subtitle:'Pemindaian kandidat berdasarkan candle harian BEI'),
      const SizedBox(height:12),
      _panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Row(children:[Icon(Icons.calendar_month,color:teal),SizedBox(width:8),Text('MODE SWING TRADING',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:.6))]),
        const SizedBox(height:8),const Text('Timeframe: 1D • Horizon: beberapa hari hingga beberapa minggu',style:TextStyle(color:muted,fontSize:11)),
        const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:loading?null:scanSwing,icon:loading?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.radar),label:Text(loading?'Memindai $scanned/$scanLimit saham...':'Pindai kandidat swing'))),
        const SizedBox(height:6),const Text('Mesin adaptif BEI bersama Backtest: Breakout, Pullback, Trend, dan Momentum. Minimal 50 candle valid. Paket Free membatasi pemindaian per sesi; daftar ini bukan seluruh BEI.',style:TextStyle(color:muted,fontSize:10,height:1.4)),
      ])),
      const SizedBox(height:12),
      _panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Row(children:[Icon(Icons.public,color:teal),SizedBox(width:8),Text('PASAR AMERIKA SERIKAT',style:TextStyle(fontWeight:FontWeight.w900))]),
        const SizedBox(height:7),
        const Text('Universe saham AS dari Nasdaq/NYSE • harga penutupan • volume • rata-rata volume 20 hari • RVOL. Data diperbarui otomatis melalui GitHub Actions.',
          style:TextStyle(color:muted,fontSize:11,height:1.4)),
        const SizedBox(height:10),
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          onPressed:usLoading?null:loadUsStocks,
          icon:usLoading?const SizedBox(width:15,height:15,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.sync),
          label:Text(usLoading?'Memuat data saham AS...':'Muat screener saham AS'))),
        if(usError.isNotEmpty) InfoBox(usError),
        if(usStocks.isNotEmpty) ...[
          Text('Top ${usStocks.length} berdasarkan RVOL',style:const TextStyle(color:teal,fontWeight:FontWeight.w800,fontSize:12)),
          const SizedBox(height:6),
          ...usStocks.take(25).map((s)=>Material(
            color:Colors.transparent,
            child:InkWell(
              borderRadius:BorderRadius.circular(17),
              onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>USStockDetailPage(stock:s))),
              child:_panel(child:Row(children:[
                Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Text('${s['symbol']??''} • ${s['name']??''}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w800)),
                  Text('Vol ${compactNum(numVal(s['volume']))} • Avg20 ${compactNum(numVal(s['avg_volume_20']))}',style:const TextStyle(color:muted,fontSize:10))
                ])),
                Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
                  Text('RVOL ${numVal(s['rvol']).toStringAsFixed(2)}x',style:TextStyle(color:numVal(s['rvol'])>=1.5?green:amber,fontWeight:FontWeight.w900)),
                  Text('${numVal(s['change_pct'])>=0?'+':''}${numVal(s['change_pct']).toStringAsFixed(2)}%',style:TextStyle(color:numVal(s['change_pct'])>=0?green:red,fontSize:11))
                ])
              ])),
            ),
          )),
          if(usStocks.isNotEmpty) Text('Update: ${usStocks.first['updated_at']??'—'}',style:const TextStyle(color:muted,fontSize:9))
        ]
      ])),
      if(error.isNotEmpty) InfoBox(error),
      if(loading) Padding(padding:const EdgeInsets.symmetric(vertical:8),child:LinearProgressIndicator(value:scanned/scanLimit,minHeight:5)),
      if(ranked.isNotEmpty) ...[
        const SizedBox(height:16),SectionTitle('Top ${ranked.length} kandidat swing','BATCH $scanned/$total'),
        const SizedBox(height:8),
        ...ranked.asMap().entries.map(
        (entry) => CandidateCard(
        analysis: entry.value,
        rank: entry.key + 1,
        ),
       ),
        const SizedBox(height:8),const InfoBox('Money Management tanpa input modal: panduan risiko 1% per transaksi, batas rugi harian 2%, maksimal 3 posisi bersamaan. Break-even: pertimbangkan memindahkan SL ke entry setelah harga mencapai TP1; trailing stop: ikuti swing low harian/ATR setelah TP1. Aplikasi belum terhubung ke broker sehingga tidak menghitung saldo, lot, atau memaksa batas risiko secara otomatis. Terapkan batas ini secara manual.'),
        FilledButton.icon(onPressed:aiLoading?null:askAi,icon:const Icon(Icons.auto_awesome),label:Text(aiLoading?'AI sedang menganalisis...':'Minta ringkasan AI Gemini')),
        if(aiSummary.isNotEmpty)_panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('RINGKASAN AI',style:TextStyle(color:teal,fontWeight:FontWeight.w900)),const SizedBox(height:8),Text(aiSummary,style:const TextStyle(height:1.5,color:Colors.white70))])),
      ],
      const SizedBox(height:16),const SectionTitle('Daftar emiten yang tersedia','API'),
      TextField(controller:search,onChanged:(_)=>setState((){}),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Cari kode atau nama saham',filled:true,fillColor:panel,border:OutlineInputBorder(borderSide:BorderSide.none))),
      if(all.isEmpty)const InfoBox('Tekan Pindai kandidat swing untuk memuat daftar instrumen.'),
      ...rows.take(60).map((e)=>InstrumentTile(item:e)),
    ]);
  }
}

class CandidateCard extends StatelessWidget {
  final StockAnalysis analysis;
  final int rank;

  const CandidateCard({
    super.key,
    required this.analysis,
    required this.rank,
  });

  @override
  Widget build(BuildContext context) {
    final instrument = <String, dynamic>{
      'symbol': analysis.symbol,
      'name': analysis.name,
      'last': analysis.close,
      'change_pct': analysis.changePct,
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StockDetailPage(instrument: instrument),
            ),
          );
        },
        child: _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: teal.withOpacity(.12),
                    child: Text(
                      '$rank',
                      style: const TextStyle(
                        color: teal,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${analysis.symbol} • ${analysis.name}',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        Text(
                          'Skor ${analysis.score.toStringAsFixed(0)}/100 • RSI ${analysis.rsi.toStringAsFixed(1)}',
                          style: const TextStyle(color: muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: muted),
                ],
              ),
              const Divider(color: panel2),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  _metric('Harga terakhir', analysis.close),
                  _metric('Entry acuan', analysis.entry),
                  _metric('Stop Loss', analysis.sl),
                  _metric('TP1', analysis.tp1),
                  _metric('TP2', analysis.tp2),
                  _metric('TP3', analysis.tp3),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                analysis.signal,
                style: const TextStyle(
                  color: teal,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Alasan tren: ${analysis.trendReason}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const SizedBox(height: 4),
              Text(
                'Alasan momentum: ${analysis.momentumReason}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const SizedBox(height: 6),
              Text(
                'Risk/Reward: TP1 1:${analysis.rr1.toStringAsFixed(2)} • '
                'TP2 1:${analysis.rr2.toStringAsFixed(2)} • '
                'TP3 1:${analysis.rr3.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: teal,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Sentuh untuk melihat detail emiten',
                style: TextStyle(color: muted, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
Widget _metric(String label,double value)=>SizedBox(width:105,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:muted,fontSize:9)),const SizedBox(height:3),Text(money(value),style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800))]));

class USStockDetailPage extends StatelessWidget {
  final Map<String, dynamic> stock;
  const USStockDetailPage({super.key, required this.stock});

  @override
  Widget build(BuildContext context) {
    final symbol = (stock['symbol'] ?? '—').toString();
    final name = (stock['name'] ?? '').toString();
    final close = numVal(stock['close']);
    final change = numVal(stock['change_pct']);
    final volume = numVal(stock['volume']);
    final avgVolume = numVal(stock['avg_volume_20']);
    final rvol = numVal(stock['rvol']);
    final updated = (stock['updated_at'] ?? '—').toString();
    final setup = (stock['setup'] ?? 'NO TRADE').toString().toUpperCase();
    final validUntilText = (stock['valid_until'] ?? '').toString();
    final validUntil = DateTime.tryParse(validUntilText);
    final expired = validUntil != null && DateTime.now().isAfter(
      DateTime(validUntil.year, validUntil.month, validUntil.day, 23, 59, 59),
    );
    final entryLow = numVal(stock['entry_low']);
    final entryHigh = numVal(stock['entry_high']);
    final stopLoss = numVal(stock['stop_loss']);
    final tp1 = numVal(stock['take_profit_1']);
    final tp2 = numVal(stock['take_profit_2']);
    final volumeNote = rvol >= 2
        ? 'Aktivitas volume sangat tinggi dibanding rata-rata 20 hari.'
        : rvol >= 1.2
            ? 'Aktivitas volume di atas rata-rata 20 hari.'
            : rvol > 0
                ? 'Aktivitas volume belum menunjukkan lonjakan besar.'
                : 'Data RVOL belum tersedia.';

    Widget metric(String label, String value) => Expanded(
      child: _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: muted, fontSize: 10)),
        const SizedBox(height: 5),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      ])),
    );

    return Scaffold(
      appBar: AppBar(title: Text('$symbol • Detail Saham AS')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(symbol, style: const TextStyle(color: teal, fontSize: 25, fontWeight: FontWeight.w900)),
          if (name.isNotEmpty) Text(name, style: const TextStyle(color: muted)),
          const SizedBox(height: 12),
          Text('\$${close.toStringAsFixed(2)}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
          Text('${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}% perubahan harian',
            style: TextStyle(color: change >= 0 ? green : red, fontWeight: FontWeight.w700)),
        ])),
        const SizedBox(height: 10),
        Row(children: [metric('RVOL', '${rvol.toStringAsFixed(2)}x'), const SizedBox(width: 8), metric('Volume', compactNum(volume))]),
        const SizedBox(height: 8),
        Row(children: [metric('Rata-rata volume 20D', compactNum(avgVolume)), const SizedBox(width: 8), metric('Perubahan', '${change.toStringAsFixed(2)}%')]),
        const SizedBox(height: 10),
        _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Interpretasi volume', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6), Text(volumeNote, style: const TextStyle(color: Colors.white70, height: 1.4)),
        ])),
        const SizedBox(height: 10),
        _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Rencana Entry Swing (1D)', style: TextStyle(fontWeight: FontWeight.w900, color: teal, fontSize: 15)),
          const SizedBox(height: 8),
          Text(expired ? 'EXPIRED • Sinyal kedaluwarsa' : setup,
            style: TextStyle(fontWeight: FontWeight.w900, color: expired ? red : setup == 'BUY SETUP' ? green : amber, fontSize: 16)),
          const SizedBox(height: 8),
          if (setup == 'BUY SETUP' && !expired) ...[
            Text('Zona entry: \$${entryLow.toStringAsFixed(2)} – \$${entryHigh.toStringAsFixed(2)}'),
            Text('Stop Loss: \$${stopLoss.toStringAsFixed(2)}'),
            Text('Take Profit 1: \$${tp1.toStringAsFixed(2)}'),
            Text('Take Profit 2: \$${tp2.toStringAsFixed(2)}'),
          ] else if (expired)
            const Text('Jangan gunakan level entry lama. Tunggu data harian terbaru dan hitung ulang rencana.')
          else ...[
            if (stock['anti_chase'] == true)
              Text('ANTI-CHASING: ${stock['anti_chase_reason'] ?? 'Hindari mengejar harga; tunggu pullback.'}', style: const TextStyle(color: amber, height: 1.4))
            else if (setup == 'WAIT')
              const Text('Tren mulai mendukung, tetapi momentum/volume belum memenuhi syarat entry. Tunggu konfirmasi.')
            else
              const Text('Belum ada kombinasi tren, momentum, dan volume yang cukup mendukung. Tidak disarankan memaksakan entry.'),
          ],
          const SizedBox(height: 8),
          Text('EMA20: \$${numVal(stock['ema20']).toStringAsFixed(2)}  •  EMA50: \$${numVal(stock['ema50']).toStringAsFixed(2)}'),
          Text('RSI14: ${numVal(stock['rsi14']).toStringAsFixed(1)}  •  ATR14: \$${numVal(stock['atr14']).toStringAsFixed(2)}'),
          Text('Berlaku sampai: ${validUntilText.isEmpty ? '—' : validUntilText} (5 hari bursa, perkiraan)'),
          Text('Dasar data: ${stock['signal_basis_date'] ?? '—'}', style: const TextStyle(color: muted, fontSize: 10)),
        ])),
        const SizedBox(height: 10),
        _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ALASAN MOMENTUM', style: TextStyle(color: teal, fontWeight: FontWeight.w900)),
          const SizedBox(height: 7),
          Text('EMA20: ${numVal(stock['ema20']) > numVal(stock['ema50']) ? 'di atas EMA50 (bias tren positif)' : 'belum di atas EMA50 (tren belum kuat)'}.', style: const TextStyle(color: Colors.white70, height: 1.45)),
          Text('RSI14 ${numVal(stock['rsi14']).toStringAsFixed(1)}: ${numVal(stock['rsi14']) >= 50 && numVal(stock['rsi14']) <= 68 ? 'momentum positif dan relatif terjaga' : numVal(stock['rsi14']) > 68 ? 'momentum kuat tetapi rawan jenuh beli' : 'momentum belum cukup kuat'}.', style: const TextStyle(color: Colors.white70, height: 1.45)),
          Text('RVOL ${rvol.toStringAsFixed(2)}x: ${rvol >= 1.5 ? 'volume meningkat kuat' : rvol >= 1 ? 'volume di sekitar/di atas rata-rata' : 'volume di bawah rata-rata 20 hari'}.', style: const TextStyle(color: Colors.white70, height: 1.45)),
          Text('Kesimpulan: ${stock['anti_chase'] == true ? 'filter anti-chasing aktif; jangan mengejar harga dan tunggu pullback' : setup == 'BUY SETUP' && !expired ? 'tren, momentum, dan volume memenuhi filter awal; tetap tunggu harga masuk zona entry' : setup == 'WAIT' && !expired ? 'sebagian kondisi mendukung, tunggu konfirmasi momentum/volume' : expired ? 'sinyal sudah kedaluwarsa; hitung ulang sebelum mengambil keputusan' : 'kombinasi indikator belum mendukung entry; hindari memaksakan transaksi'}.', style: const TextStyle(color: Colors.white70, height: 1.45)),
        ])),
        const SizedBox(height: 10),
        _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('MONEY MANAGEMENT', style: TextStyle(color: teal, fontWeight: FontWeight.w900)),
          const SizedBox(height: 7),
          const Text('Risiko per transaksi: 1% (batas keras 2%).'),
          const Text('Batas rugi harian: 2%.'),
          const Text('Maksimal alokasi per posisi: 20%.'),
          const Text('Batas total risiko posisi terbuka: 6%.'),
          const Text('Maksimal posisi bersamaan: 3.'),
          const Text('Risk/Reward minimum: 1:2.'),
          const SizedBox(height: 5),
          const Text('Panduan persentase, bukan nominal. Tidak terhubung ke saldo atau order broker; penerapan dilakukan manual.', style: TextStyle(color: muted, fontSize: 11, height: 1.4)),
        ])),
        const SizedBox(height: 8),
        const InfoBox('Rencana ini dihitung dari candle harian (EMA20/50, RSI14, ATR14, dan RVOL), bukan harga real-time. Masa berlaku 5 hari kerja hanya perkiraan hari bursa dan tidak memperhitungkan semua hari libur bursa AS. Jika harga sudah bergerak jauh dari zona entry, jangan mengejar harga; tunggu kalkulasi terbaru. Ini bukan jaminan profit.'),
        const SizedBox(height: 8),
        Text('Pembaruan data: $updated', style: const TextStyle(color: muted, fontSize: 10)),
      ]),
    );
  }
}


class AnalysisPage extends StatefulWidget {
  const AnalysisPage({super.key});
  @override State<AnalysisPage> createState()=>_AnalysisPageState();
}

class _AnalysisPageState extends State<AnalysisPage> {
  final api=ApiService();
  final ctrl=TextEditingController();
  String market='BEI';
  bool loading=false;
  StockAnalysis? result;
  String error='';

  Future<List<Map<String,dynamic>>> _usHistory(String ticker) async {
    final encoded=Uri.encodeComponent(ticker.toUpperCase());
    final uri=Uri.parse('https://query1.finance.yahoo.com/v8/finance/chart/$encoded?range=5y&interval=1d&events=history');
    final res=await http.get(uri,headers:{'User-Agent':'Mozilla/5.0'})
        .timeout(const Duration(seconds:35));
    if(res.statusCode!=200) {
      throw Exception('Data historis saham AS gagal dimuat (HTTP ${res.statusCode}).');
    }
    final decoded=jsonDecode(res.body);
    final root=decoded is Map?decoded['chart']:null;
    if(root is! Map || root['result'] is! List || (root['result'] as List).isEmpty) {
      final apiError=root is Map?root['error']:null;
      final message=apiError is Map?(apiError['description']??'Ticker tidak ditemukan'):'Respons data tidak valid';
      throw Exception('Data saham AS tidak tersedia: $message.');
    }
    final data=(root['result'] as List).first as Map;
    final indicators=data['indicators'] as Map;
    final quote=(indicators['quote'] as List).first as Map;
    final ts=data['timestamp'] as List;
    final out=<Map<String,dynamic>>[];
    for(int i=0;i<ts.length;i++) {
      final o=(quote['open'] as List)[i], h=(quote['high'] as List)[i];
      final l=(quote['low'] as List)[i], c=(quote['close'] as List)[i];
      if(o==null||h==null||l==null||c==null) continue;
      final volumes=quote['volume'] as List?;
      out.add({
        'date':DateTime.fromMillisecondsSinceEpoch((ts[i] as num).toInt()*1000).toIso8601String(),
        'open':o,'high':h,'low':l,'close':c,
        'volume':volumes!=null&&i<volumes.length?(volumes[i]??0):0,
      });
    }
    return out;
  }

  Future<void> run() async {
    final symbol=ctrl.text.trim().toUpperCase();
    if(market=='BEI'&&!RegExp(r'^[A-Z]{4}$').hasMatch(symbol)) {
      setState(()=>error='Masukkan kode saham BEI 4 huruf, misalnya BBCA.');
      return;
    }
    if(market=='AS'&&!RegExp(r'^[A-Z][A-Z0-9.-]{0,9}$').hasMatch(symbol)) {
      setState(()=>error='Masukkan ticker AS yang valid, misalnya AAPL, MSFT, atau BRK-B.');
      return;
    }
    setState(()=>{loading=true,error='',result=null});
    try {
      final bars=market=='BEI'?await api.daily(symbol):await _usHistory(symbol);
      final analysis=market=='BEI'
          ?analyzeDaily({'symbol':symbol,'name':symbol,'last':bars.isNotEmpty?bars.last['close']:0,'change_pct':0},bars)
          :analyzeUsDaily(symbol,bars);
      if(mounted)setState(()=>result=analysis);
    } catch(e) {
      if(mounted)setState(()=>error=e.toString().replaceFirst('Exception: ',''));
    } finally {
      if(mounted)setState(()=>loading=false);
    }
  }

  @override void dispose(){ctrl.dispose();super.dispose();}

  @override Widget build(BuildContext context)=>ListView(
    padding:const EdgeInsets.all(18),
    children:[
      const PageTitle(title:'Analisis Saham',subtitle:'Analisis teknikal harian untuk BEI dan Amerika'),
      const SizedBox(height:14),
      _panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('PILIH PASAR',style:TextStyle(color:teal,fontWeight:FontWeight.w900,fontSize:11)),
        const SizedBox(height:8),
        SegmentedButton<String>(
          segments:const [
            ButtonSegment(value:'BEI',label:Text('BEI')),
            ButtonSegment(value:'AS',label:Text('Amerika')),
          ],
          selected:{market},
          onSelectionChanged:(v){
            setState((){
              market=v.first;
              result=null;
              error='';
              ctrl.clear();
            });
          },
        ),
        const SizedBox(height:12),
        TextField(
          controller:ctrl,
          textCapitalization:TextCapitalization.characters,
          autocorrect:false,
          decoration:InputDecoration(
            prefixIcon:const Icon(Icons.search),
            hintText:market=='BEI'?'Kode saham, contoh BBCA':'Ticker AS, contoh AAPL atau MSFT',
            filled:true,fillColor:panel,border:const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height:10),
        SizedBox(width:double.infinity,child:FilledButton.icon(
          onPressed:loading?null:run,
          icon:loading?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.auto_awesome),
          label:Text(loading?'Mengambil data historis...':'Analisis saham'),
        )),
        const SizedBox(height:8),
        Text(
          market=='BEI'
            ?'BEI: metode teknikal adaptif yang sama dengan Screener dan Backtest BEI.'
            :'AS: metode teknikal lama dipertahankan (EMA20 > EMA50 > EMA200, harga di atas EMA20, RSI14 50–70). Data harian historis Yahoo Finance.',
          style:const TextStyle(color:muted,fontSize:10,height:1.5),
        ),
      ])),
      if(error.isNotEmpty) InfoBox(error),
      if(result!=null)...[
        const SizedBox(height:14),
        _panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            Expanded(child:Text('${result!.symbol} • ${result!.name}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800))),
            Text(result!.signal,style:TextStyle(color:result!.signal=='BUY SETUP'?green:amber,fontWeight:FontWeight.w900)),
          ]),
          const SizedBox(height:12),
          Text('Harga penutupan: ${market=='AS'?'\$':''}${result!.close.toStringAsFixed(2)}'),
          Text('Perubahan harian: ${result!.changePct>=0?'+':''}${result!.changePct.toStringAsFixed(2)}%'),
          Text('Skor teknikal: ${result!.score.toStringAsFixed(0)}/100'),
          Text('RSI 14: ${result!.rsi.toStringAsFixed(1)}'),
          Text('EMA20: ${market=='AS'?'\$':''}${result!.ema20.toStringAsFixed(2)}'),
          Text('EMA50: ${market=='AS'?'\$':''}${result!.ema50.toStringAsFixed(2)}'),
          Text('EMA200: ${market=='AS'?'\$':''}${result!.ema200.toStringAsFixed(2)}'),
          Text('ATR14: ${market=='AS'?'\$':''}${result!.atr.toStringAsFixed(2)}'),
          if(market=='AS') Text('RVOL: ${result!.rvol.toStringAsFixed(2)}x'),
          Text('Jumlah candle valid: ${result!.bars}'),
          if(result!.signalDate!=null) Text('Tanggal data terakhir: ${result!.signalDate!.toIso8601String().substring(0,10)}'),
          const Divider(color:panel2),
          Text(result!.reason,style:const TextStyle(color:Colors.white70,height:1.5)),
          if(market=='AS'&&result!.signal=='BUY SETUP')...[
            const SizedBox(height:10),
            const Text('LEVEL REFERENSI (USD)',style:TextStyle(color:teal,fontWeight:FontWeight.w900)),
            Text('Entry referensi: \$${result!.entry.toStringAsFixed(2)}'),
            Text('Stop Loss: \$${result!.sl.toStringAsFixed(2)}'),
            Text('Take Profit 1: \$${result!.tp1.toStringAsFixed(2)}'),
            Text('Take Profit 2: \$${result!.tp2.toStringAsFixed(2)}'),
            Text('Take Profit 3: \$${result!.tp3.toStringAsFixed(2)}'),
          ],
        ])),
        const SizedBox(height:8),
        InfoBox(market=='AS'
          ?'Analisis AS memakai candle harian historis dan mempertahankan aturan teknikal lama. Harga dapat tertunda; level hanya referensi, bukan harga real-time atau rekomendasi beli. Data Yahoo Finance dapat berubah atau tidak tersedia untuk ticker tertentu.'
          :'Analisis BEI memakai candle harian dari API BEI, bukan harga real-time. Sinyal bukan jaminan profit.'),
      ],
      const SizedBox(height:12),
      const InfoBox('Analisis saham AS pada menu ini berbeda dari Screener AS: masukkan ticker satu per satu untuk menghitung ulang indikator dari riwayat harga.'),
    ],
  );
}

class AlertsPage extends StatefulWidget{const AlertsPage({super.key});@override State<AlertsPage> createState()=>_AlertsPageState();}
class _AlertsPageState extends State<AlertsPage>{final api=ApiService();bool loading=false;String error='';List<Map<String,dynamic>> rows=[];Future<void> load()async{setState(()=>{loading=true,error=''});try{final d=await api.news();setState(()=>rows=d);}catch(e){setState(()=>error=e.toString().replaceFirst('Exception: ',''));}finally{if(mounted)setState(()=>loading=false);}}
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[const PageTitle(title:'Berita & Alert',subtitle:'Feed berita pasar dari Api.co.id'),const SizedBox(height:14),FilledButton.icon(onPressed:loading?null:load,icon:const Icon(Icons.refresh),label:Text(loading?'Memuat berita...':'Muat berita pasar')),if(error.isNotEmpty)InfoBox(error),if(rows.isEmpty)const InfoBox('Belum ada berita dimuat. Endpoint berita tersedia di paket Free.'),...rows.map((e)=>_panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text((e['title']??e['headline']??'Berita pasar').toString(),style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:6),Text((e['summary']??e['description']??e['source']??'').toString(),style:const TextStyle(color:Colors.white70,fontSize:12)),const SizedBox(height:5),Text((e['published_at']??e['date']??'').toString(),style:const TextStyle(color:muted,fontSize:10))])))]);}

class MorePage extends StatefulWidget{const MorePage({super.key});@override State<MorePage> createState()=>_MorePageState();}
class _MorePageState extends State<MorePage>{
 final api=ApiService(); final ai=GeminiService(); String apiStatus='Memeriksa...'; String aiStatus='Memeriksa...';
 @override void initState(){super.initState();check();}
 Future<void>check()async{final k=await api.getKey();final a=await ai.getKey();if(mounted)setState(()=>{apiStatus:k==null||k.isEmpty?'API saham belum disimpan':'API saham tersimpan aman di perangkat.',aiStatus:a==null||a.isEmpty?'API AI Gemini belum disimpan':'API AI Gemini tersimpan aman di perangkat.'});}
 Future<void>edit({required bool isAi})async{
   final current=isAi?await ai.getKey():await api.getKey(); if(!mounted)return;
   final c=TextEditingController(text:current??'');
   final value=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:panel,title:Text(isAi?'API Key AI • Gemini':'API Key Saham • Api.co.id'),content:TextField(controller:c,obscureText:true,autocorrect:false,decoration:InputDecoration(hintText:isAi?'Tempel Gemini API Key':'Tempel Api.co.id API Key')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text.trim()),child:const Text('Simpan'))]));
   if(value!=null&&value.isNotEmpty){if(isAi)await ai.saveKey(value);else await api.saveKey(value);await check();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('API Key disimpan secara lokal.')));}
 }
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(18),children:[
  const PageTitle(title:'Lainnya',subtitle:'Pengaturan koneksi data dan AI'),const SizedBox(height:18),
  _panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('SUMBER DATA SAHAM',style:TextStyle(color:teal,fontWeight:FontWeight.w900,letterSpacing:1)),const SizedBox(height:8),Text(apiStatus,style:const TextStyle(color:Colors.white70)),const SizedBox(height:10),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:()=>edit(isAi:false),icon:const Icon(Icons.key),label:const Text('Atur API Key Api.co.id'))),TextButton.icon(onPressed:()async{await api.clearKey();await check();},icon:const Icon(Icons.delete_outline),label:const Text('Hapus API saham'))])),
  const SizedBox(height:12),_panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('KECERDASAN BUATAN',style:TextStyle(color:teal,fontWeight:FontWeight.w900,letterSpacing:1)),const SizedBox(height:8),Text(aiStatus,style:const TextStyle(color:Colors.white70)),const SizedBox(height:10),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:()=>edit(isAi:true),icon:const Icon(Icons.auto_awesome),label:const Text('Atur API Key AI Gemini'))),TextButton.icon(onPressed:()async{await ai.clearKey();await check();},icon:const Icon(Icons.delete_outline),label:const Text('Hapus API AI'))])),
  const SizedBox(height:12),const InfoBox('AI Gemini sekarang diminta menjelaskan keputusan per saham: tren EMA, momentum RSI, alasan entry, TP1–TP3, Stop Loss, Risk/Reward, risiko, dan kondisi pembatalan. AI tidak boleh mengarang data yang tidak tersedia.'),
  const InfoBox('Money Management tanpa modal: panduan risiko 1% per transaksi, batas rugi harian 2%, maksimal 3 posisi. Break-even dapat dipertimbangkan setelah TP1; trailing stop mengikuti swing low/ATR. Ini parameter panduan manual; belum terhubung ke saldo broker atau eksekusi order.'),
  const InfoBox('Keamanan: key disimpan di secure storage perangkat, tetapi key yang dipakai langsung dari APK masih dapat diekstrak oleh pihak yang menguasai perangkat. Untuk aplikasi publik, gunakan backend pribadi.'),
  const InfoBox('Paket Api.co.id Free memiliki batas 500 hit/bulan. Karena setiap emiten membutuhkan request riwayat harian, pemindaian seluruh saham BEI setiap hari belum dapat dilakukan dengan paket ini.'),
  const SizedBox(height:12),const MenuRow(icon:Icons.info_outline,title:'Tentang Daya AI Pro',subtitle:'Versi 0.6.0 • Swing + Gemini + IDX/US + Device License')
 ]);
}

class BrandHeader extends StatelessWidget{const BrandHeader({super.key});@override Widget build(BuildContext context)=>Row(children:[Container(width:42,height:42,decoration:BoxDecoration(color:teal.withOpacity(.14),borderRadius:BorderRadius.circular(13)),child:const Icon(Icons.show_chart,color:teal,size:28)),const SizedBox(width:10),const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Daya AI Pro',style:TextStyle(fontSize:21,fontWeight:FontWeight.w800)),Text('AI Analyst Saham Indonesia',style:TextStyle(color:muted,fontSize:12))]))]);}
class PageTitle extends StatelessWidget{final String title,subtitle;const PageTitle({super.key,required this.title,required this.subtitle});@override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),const SizedBox(height:5),Text(subtitle,style:const TextStyle(color:muted,fontSize:12))]);}
class SectionTitle extends StatelessWidget{final String title,tag;const SectionTitle(this.title,this.tag,{super.key});@override Widget build(BuildContext context)=>Row(children:[Expanded(child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800))),Text(tag,style:const TextStyle(color:teal,fontSize:10,fontWeight:FontWeight.bold))]);}
Widget _panel({required Widget child})=>Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(17),border:Border.all(color:teal.withOpacity(.12))),child:child);
Widget _statBox(String title,String value)=>Expanded(child:_panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(color:muted,fontSize:10)),const SizedBox(height:6),Text(value,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:13))])));
class InfoBox extends StatelessWidget{final String text;const InfoBox(this.text,{super.key});@override Widget build(BuildContext context)=>Container(margin:const EdgeInsets.symmetric(vertical:7),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:amber.withOpacity(.07),borderRadius:BorderRadius.circular(12),border:Border.all(color:amber.withOpacity(.18))),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.info_outline,color:amber,size:18),const SizedBox(width:8),Expanded(child:Text(text,style:const TextStyle(color:Colors.white70,fontSize:11,height:1.45)))]));}
class InstrumentTile extends StatelessWidget {
  final Map<String, dynamic> item;
  const InstrumentTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final ch = numVal(item['change_pct']);
    final symbol = (item['symbol'] ?? '').toString().toUpperCase();
    final name = (item['name'] ?? symbol).toString();
    return Material(
      color: panel,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: symbol.isEmpty ? null : () {
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => StockDetailPage(instrument: Map<String, dynamic>.from(item)),
          ));
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: teal.withOpacity(.10)),
          ),
          child: Row(children: [
            CircleAvatar(
              backgroundColor: teal.withOpacity(.12),
              child: Text(symbol.isEmpty ? '?' : symbol.substring(0, 1), style: const TextStyle(color: teal)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(symbol.isEmpty ? '—' : symbol, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 10)),
            ])),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(numVal(item['last'])), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              Text('${ch >= 0 ? '+' : ''}${ch.toStringAsFixed(2)}%', style: TextStyle(color: ch >= 0 ? green : red, fontSize: 11, fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(width: 5),
            const Icon(Icons.chevron_right, color: muted, size: 19),
          ]),
        ),
      ),
    );
  }
}


// Mencari metrik secara toleran terhadap variasi nama field API.
String _normalKey(String value) => value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

dynamic _findFundamentalValue(dynamic node, Set<String> aliases) {
  if (node is Map) {
    for (final entry in node.entries) {
      final key = _normalKey(entry.key.toString());
      if (aliases.contains(key)) return entry.value;
    }
    for (final value in node.values) {
      final found = _findFundamentalValue(value, aliases);
      if (found != null) return found;
    }
  } else if (node is List) {
    for (final value in node) {
      final found = _findFundamentalValue(value, aliases);
      if (found != null) return found;
    }
  }
  return null;
}

double? _fundamentalNumber(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is Map) {
    for (final key in ['value', 'current', 'ttm', 'ratio']) {
      if (value[key] != null) return _fundamentalNumber(value[key]);
    }
  }
  if (value is String) {
    final cleaned = value.replaceAll(',', '').replaceAll('%', '').trim();
    return double.tryParse(cleaned);
  }
  return null;
}

String _fundamentalDisplay(dynamic value, {bool percent = false, String suffix = 'x'}) {
  final number = _fundamentalNumber(value);
  if (number == null) return 'N/A';
  return percent ? '${number.toStringAsFixed(2)}%' : '${number.toStringAsFixed(2)}$suffix';
}

String _fundamentalDate(Map<String, dynamic>? data) {
  if (data == null) return 'Tanggal data tidak tersedia';
  dynamic value;
  final meta = data['meta'];
  if (meta is Map) value = meta['as_of'] ?? meta['updated_at'] ?? meta['date'];
  value ??= data['as_of'] ?? data['updated_at'] ?? data['date'];
  if (value == null) return 'Tanggal data tidak tersedia';
  final parsed = DateTime.tryParse(value.toString());
  return parsed == null ? 'Tanggal data: ${value.toString()}' : 'Data per ${parsed.toLocal().toString().split(' ').first}';
}

class StockDetailPage extends StatefulWidget {
  final Map<String, dynamic> instrument;
  const StockDetailPage({super.key, required this.instrument});
  @override
  State<StockDetailPage> createState() => _StockDetailPageState();
}

class _StockDetailPageState extends State<StockDetailPage> {
  final api = ApiService();
  static const storage = FlutterSecureStorage();
  bool loading = true;
  String error = '';
  StockAnalysis? analysis;
  bool entryInvalidated = false;
  Map<String, dynamic>? fundamental;
  bool fundamentalLoading = true;
  String fundamentalError = '';

  @override
  void initState() { super.initState(); loadAnalysis(); }

  Future<void> loadAnalysis() async {
    final symbol = (widget.instrument['symbol'] ?? '').toString().toUpperCase();
    try {
      final bars = await api.daily(symbol);
      final fresh = analyzeDaily(widget.instrument, bars);
      Map<String, dynamic>? stats;
      String statsError = '';
      try {
        stats = await api.keyStats(symbol);
        if (stats.isEmpty) statsError = 'Data fundamental belum tersedia dari API.';
      } catch (e) {
        statsError = e.toString().replaceFirst('Exception: ', '');
      }
      final key = 'entry_protection_$symbol';
      final raw = await storage.read(key: key);
      Map<String, dynamic>? saved;
      if (raw != null && raw.isNotEmpty) {
        try { saved = Map<String, dynamic>.from(jsonDecode(raw) as Map); } catch (_) { saved = null; }
      }

      DateTime? savedUntil = saved == null ? null : DateTime.tryParse((saved['valid_until'] ?? '').toString());
      final today = DateTime.now();
      final expired = savedUntil != null && today.isAfter(DateTime(savedUntil.year, savedUntil.month, savedUntil.day, 23, 59, 59));
      if (saved != null && (savedUntil == null || expired)) {
        await storage.delete(key: key);
        saved = null;
      }

      if (saved == null && fresh.signal == 'BUY SETUP' && fresh.validUntil != null) {
        saved = {
          'entry_low': fresh.entryLow, 'entry_high': fresh.entryHigh,
          'stop_loss': fresh.sl, 'tp1': fresh.tp1, 'tp2': fresh.tp2, 'tp3': fresh.tp3,
          'rr1': fresh.rr1, 'rr2': fresh.rr2, 'rr3': fresh.rr3,
          'signal_date': fresh.signalDate?.toIso8601String(),
          'valid_until': fresh.validUntil!.toIso8601String(),
          'invalidated': false,
        };
        await storage.write(key: key, value: jsonEncode(saved));
      }

      var invalidated = saved?['invalidated'] == true;
      if (saved != null && !invalidated) {
        final currentPrice = numVal(widget.instrument['last']) > 0
            ? numVal(widget.instrument['last']) : fresh.close;
        final savedLow = numVal(saved['entry_low']);
        if (savedLow > 0 && currentPrice > 0 && currentPrice < savedLow) {
          invalidated = true;
          saved['invalidated'] = true;
          saved['invalidated_at'] = DateTime.now().toIso8601String();
          await storage.write(key: key, value: jsonEncode(saved));
        }
      }

      StockAnalysis result = fresh;
      if (saved != null) {
        final signalDate = DateTime.tryParse((saved['signal_date'] ?? '').toString());
        result = StockAnalysis(
          symbol: fresh.symbol, name: fresh.name,
          signal: invalidated ? 'NO TRADE' : 'BUY SETUP',
          reason: invalidated ? 'Entry Protection aktif: harga turun di bawah batas bawah zona entry. Sinyal dibatalkan sampai masa berlaku 5 hari bursa berakhir.' : fresh.reason,
          close: fresh.close, changePct: fresh.changePct, score: fresh.score,
          rsi: fresh.rsi, ema20: fresh.ema20, ema50: fresh.ema50, ema200: fresh.ema200, atr: fresh.atr,
          volume: fresh.volume, avgVolume20: fresh.avgVolume20, rvol: fresh.rvol,
          entry: (numVal(saved['entry_low']) + numVal(saved['entry_high'])) / 2,
          entryLow: numVal(saved['entry_low']), entryHigh: numVal(saved['entry_high']),
          tp1: numVal(saved['tp1']), tp2: numVal(saved['tp2']), tp3: numVal(saved['tp3']),
          sl: numVal(saved['stop_loss']), rr1: numVal(saved['rr1']), rr2: numVal(saved['rr2']), rr3: numVal(saved['rr3']),
          trendReason: fresh.trendReason, momentumReason: fresh.momentumReason,
          riskReason: fresh.riskReason, antiChase: fresh.antiChase,
          antiChaseReason: fresh.antiChaseReason, bars: fresh.bars,
          signalDate: signalDate ?? fresh.signalDate,
          validUntil: savedUntil ?? fresh.validUntil,
        );
      }
      if (mounted) setState(() {
        analysis = result;
        entryInvalidated = invalidated;
        fundamental = stats;
        fundamentalError = statsError;
        fundamentalLoading = false;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() {
        loading = false;
        if (fundamentalLoading) fundamentalLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = analysis;
    final symbol = (widget.instrument['symbol'] ?? '—').toString();
    final name = (widget.instrument['name'] ?? symbol).toString();
    final price = numVal(widget.instrument['last']) > 0 ? numVal(widget.instrument['last']) : (a?.close ?? 0);
    final change = numVal(widget.instrument['change_pct']);
    final volumeNote = a == null ? 'Memuat data volume…' : a.rvol >= 2
        ? 'Aktivitas volume sangat tinggi dibanding rata-rata 20 hari.'
        : a.rvol >= 1.2 ? 'Aktivitas volume di atas rata-rata 20 hari.'
        : a.rvol > 0 ? 'Aktivitas volume belum menunjukkan lonjakan besar.' : 'Data RVOL belum tersedia.';
    final expired = a?.validUntil != null && DateTime.now().isAfter(DateTime(a!.validUntil!.year, a.validUntil!.month, a.validUntil!.day, 23, 59, 59));
    Widget metric(String label, String value) => Expanded(child: _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: muted, fontSize: 10)), const SizedBox(height: 5),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
    ])));

    return Scaffold(
      appBar: AppBar(title: Text('$symbol • Detail Saham BEI')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(symbol, style: const TextStyle(color: teal, fontSize: 25, fontWeight: FontWeight.w900)),
          if (name.isNotEmpty) Text(name, style: const TextStyle(color: muted)),
          const SizedBox(height: 12),
          Text(money(price), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
          Text('${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}% perubahan harian', style: TextStyle(color: change >= 0 ? green : red, fontWeight: FontWeight.w700)),
        ])),
        const SizedBox(height: 10),
        Row(children: [metric('RVOL', a == null ? 'Memuat…' : '${a.rvol.toStringAsFixed(2)}x'), const SizedBox(width: 8), metric('Volume', a == null ? 'Memuat…' : '${compactNum(a.volume)} lembar')]),
        const SizedBox(height: 8),
        Row(children: [metric('Rata-rata volume 20D', a == null ? 'Memuat…' : '${compactNum(a.avgVolume20)} lembar'), const SizedBox(width: 8), metric('Perubahan', '${change.toStringAsFixed(2)}%')]),
        const SizedBox(height: 10),
        _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Interpretasi volume', style: TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 6),
          Text(volumeNote, style: const TextStyle(color: Colors.white70, height: 1.4)),
        ])),
        const SizedBox(height: 10),
        const SectionTitle('Analisis fundamental', 'BEI • KEY STATS'),
        _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('VALUASI & PROFITABILITAS', style: TextStyle(color: teal, fontWeight: FontWeight.w900)),
          const SizedBox(height: 9),
          if (fundamentalLoading)
            const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator()))
          else if (fundamental == null || fundamental!.isEmpty)
            Text(fundamentalError.isEmpty ? 'Data fundamental belum tersedia.' : fundamentalError,
              style: const TextStyle(color: muted, height: 1.4))
          else ...[
            Row(children: [
              metric('PER / P-E TTM', _fundamentalDisplay(_findFundamentalValue(fundamental,
                {'per', 'pe', 'pe ratio', 'trailing pe', 'pe ttm', 'price to earnings', 'price to earnings ratio', 'price earnings ratio'}.map(_normalKey).toSet()))),
              const SizedBox(width: 8),
              metric('PBV / P-B', _fundamentalDisplay(_findFundamentalValue(fundamental,
                {'pbv', 'pbv ratio', 'pb', 'pb ratio', 'price to book', 'price to book value', 'price to book ratio', 'price book ratio'}.map(_normalKey).toSet()))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              metric('EPS', _fundamentalDisplay(_findFundamentalValue(fundamental,
                {'eps', 'eps ttm', 'earning per share', 'earnings per share'}.map(_normalKey).toSet()), suffix: '')),
              const SizedBox(width: 8),
              metric('ROE', _fundamentalDisplay(_findFundamentalValue(fundamental,
                {'roe', 'return on equity', 'return on average equity'}.map(_normalKey).toSet()), percent: true)),
            ]),
            const SizedBox(height: 8),
            Text(_fundamentalDate(fundamental), style: const TextStyle(color: muted, fontSize: 10)),
            const Text('PER dan PBV perlu dibandingkan dengan perusahaan sejenis dalam sektor yang sama. Nilai N/A berarti field tidak tersedia dari API, bukan nol.',
              style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.4)),
          ],
        ])),
        const SizedBox(height: 10),
        const SectionTitle('Analisis teknikal', 'DATA HARIAN'),
        if (loading) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
        if (error.isNotEmpty) InfoBox(error),
        if (a != null) ...[
          _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Rencana Entry Swing (1D)', style: TextStyle(fontWeight: FontWeight.w900, color: teal, fontSize: 15)),
            const SizedBox(height: 8),
            Text(expired ? 'EXPIRED • Sinyal kedaluwarsa' : a.signal,
              style: TextStyle(fontWeight: FontWeight.w900, color: expired || a.signal == 'NO TRADE' ? red : a.signal == 'BUY SETUP' ? green : amber, fontSize: 16)),
            const SizedBox(height: 8),
            if (expired) const Text('Jangan gunakan level entry lama. Tunggu data harian terbaru dan hitung ulang rencana.')
            else if (entryInvalidated) const Text('ENTRY PROTECTION: harga turun di bawah batas bawah zona entry. Sinyal dibatalkan; tidak ada sinyal entry ulang sampai masa 5 hari bursa berakhir.', style: TextStyle(color: red, height: 1.4))
            else if (a.antiChase) Text('ANTI-CHASING: ${a.antiChaseReason}', style: const TextStyle(color: amber, height: 1.4))
            else if (a.signal == 'BUY SETUP') ...[
              Text('Zona entry: ${money(a.entryLow)} – ${money(a.entryHigh)}'),
              Text('Stop Loss: ${money(a.sl)}'), Text('Take Profit 1: ${money(a.tp1)}'), Text('Take Profit 2: ${money(a.tp2)}'),
            ] else if (a.signal == 'WAIT') const Text('Tren mulai mendukung, tetapi momentum/volume belum memenuhi syarat entry. Tunggu konfirmasi.')
            else const Text('Belum ada kombinasi tren, momentum, dan volume yang cukup mendukung. Tidak disarankan memaksakan entry.'),
            const SizedBox(height: 8),
            Text('EMA20: ${money(a.ema20)} • EMA50: ${money(a.ema50)} • EMA200: ${money(a.ema200)}'),
            Text('RSI14: ${a.rsi.toStringAsFixed(1)} • ATR14: ${money(a.atr)}'),
            Text('Berlaku sampai: ${a.validUntil == null ? '—' : '${a.validUntil!.year}-${a.validUntil!.month.toString().padLeft(2,'0')}-${a.validUntil!.day.toString().padLeft(2,'0')}'} (5 hari bursa)'),
            Text('Dasar data: ${a.signalDate?.toIso8601String().split('T').first ?? '—'}', style: const TextStyle(color: muted, fontSize: 10)),
            Text('Jumlah candle harian: ${a.bars}', style: const TextStyle(color: muted, fontSize: 10)),
          ])),
          const SizedBox(height: 10),
          _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('ALASAN MOMENTUM', style: TextStyle(color: teal, fontWeight: FontWeight.w900)), const SizedBox(height: 7),
            Text(a.trendReason, style: const TextStyle(color: Colors.white70, height: 1.45)),
            Text('RSI14 ${a.rsi.toStringAsFixed(1)}: ${a.momentumReason}', style: const TextStyle(color: Colors.white70, height: 1.45)),
            Text('RVOL ${a.rvol.toStringAsFixed(2)}x: ${a.rvol >= 1.5 ? 'volume meningkat kuat' : a.rvol >= 1 ? 'volume di sekitar/di atas rata-rata' : 'volume di bawah rata-rata 20 hari'}.', style: const TextStyle(color: Colors.white70, height: 1.45)),
            Text('Kesimpulan: ${a.antiChase ? 'filter anti-chasing aktif; hindari mengejar harga' : entryInvalidated ? 'Entry Protection aktif; sinyal dibatalkan sampai masa berlaku habis' : a.signal == 'BUY SETUP' ? 'tren, momentum, dan volume memenuhi filter awal; tetap tunggu harga masuk zona entry' : a.signal == 'WAIT' ? 'sebagian kondisi mendukung, tunggu konfirmasi momentum/volume' : 'kombinasi indikator belum mendukung entry'}.', style: const TextStyle(color: Colors.white70, height: 1.45)),
          ])),
          const SizedBox(height: 10),
          _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('MONEY MANAGEMENT', style: TextStyle(color: teal, fontWeight: FontWeight.w900)), const SizedBox(height: 7),
            Text(a.riskReason, style: const TextStyle(color: Colors.white70)),
            const Text('Risiko per transaksi: 1% (batas keras 2%).'), const Text('Batas rugi harian: 2%.'),
            const Text('Maksimal alokasi per posisi: 20%.'), const Text('Batas total risiko posisi terbuka: 6%.'),
            const Text('Maksimal posisi bersamaan: 3.'), const Text('Risk/Reward minimum: 1:2.'),
            Text('Risk/Reward: TP1 1:${a.rr1.toStringAsFixed(2)} • TP2 1:${a.rr2.toStringAsFixed(2)} • TP3 1:${a.rr3.toStringAsFixed(2)}'),
            const SizedBox(height: 5),
            const Text('Panduan persentase, bukan nominal. Tidak terhubung ke saldo atau order broker; penerapan dilakukan manual.', style: TextStyle(color: muted, fontSize: 11, height: 1.4)),
          ])),
        ],
        const SizedBox(height: 8),
        const InfoBox('Analisis memakai candle harian dari API BEI (OHLCV), bukan harga real-time. Entry Protection menyimpan sinyal di perangkat: jika harga turun di bawah batas bawah entry sebelum transaksi dilakukan, status NO TRADE dipertahankan sampai masa sinyal 5 hari bursa berakhir. Hitungan masa berlaku mengecualikan akhir pekan, tetapi belum memperhitungkan seluruh hari libur BEI. Ini bukan jaminan profit.'),
      ]),
    );
  }
}

Widget _metricBox(String label, String value) => Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(12)),
  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(color: muted, fontSize: 11)),
    const SizedBox(height: 5),
    Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
  ]),
);

class MenuRow extends StatelessWidget{final IconData icon;final String title,subtitle;const MenuRow({super.key,required this.icon,required this.title,required this.subtitle});@override Widget build(BuildContext context)=>Container(decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(14)),child:ListTile(leading:const Icon(Icons.info_outline,color:teal),title:Text(title,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13)),subtitle:Text(subtitle,style:const TextStyle(color:muted,fontSize:11))));}
String money(double v)=>v==0?'—':'Rp ${v.toStringAsFixed(0)}';
