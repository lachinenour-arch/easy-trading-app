import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'market_mobile.dart' if (dart.library.js_interop) 'market_web.dart';
import 'dart:typed_data';
import 'palette.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'api_service.dart';
import 'fees.dart';
import 'models.dart';
import 'guard.dart';
import 'assistant.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EasyTradeApp());
}

const _tabNums = [FontFeature.tabularFigures()];

class EasyTradeApp extends StatelessWidget {
  const EasyTradeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Easy Trade',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        useMaterial3: true,
        scaffoldBackgroundColor: Palette.bg,
        colorScheme: const ColorScheme.light(
          primary: Palette.accent,
          onPrimary: Palette.bg,
          primaryContainer: Palette.surfaceAlt, onPrimaryContainer: Palette.text,
          secondary: Palette.rose, onSecondary: Palette.bg,
          secondaryContainer: Palette.surfaceAlt, onSecondaryContainer: Palette.text,
          tertiary: Palette.text, onTertiary: Palette.bg,
          onError: Palette.bg, errorContainer: Palette.surfaceAlt, onErrorContainer: Palette.text,
          onSurface: Palette.text, onSurfaceVariant: Palette.rose,
          outline: Palette.rose, outlineVariant: Palette.border,
          surfaceContainerLowest: Palette.bg, surfaceContainerLow: Palette.surface,
          surfaceContainer: Palette.surface, surfaceContainerHigh: Palette.surfaceAlt,
          surfaceContainerHighest: Palette.surfaceAlt, surfaceTint: Palette.surface,
          inverseSurface: Palette.text, onInverseSurface: Palette.bg,
          inversePrimary: Palette.surface,
          surface: Palette.surface,
          error: Palette.loss,
        ),
        dividerColor: Palette.border,
        filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
          backgroundColor: Palette.rose, foregroundColor: Palette.bg)),
        appBarTheme: const AppBarTheme(
          backgroundColor: Palette.bg,
          foregroundColor: Palette.text,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Palette.surface,
          indicatorColor: Palette.pink,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? Palette.accent : Palette.muted,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? Palette.accent : Palette.muted,
            );
          }),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Palette.surfaceAlt,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Palette.mauve),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Palette.mauve),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Palette.accent, width: 1.4),
          ),
          labelStyle: const TextStyle(color: Palette.muted, fontSize: 13),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 6;
  String _chart = '';
  int _reload = 0;
  bool _storageOk = true;
  AppSettings _settings = const AppSettings();
  List<Position> _positions = [];
  List<ScannerSetup> _setups = [];
  bool _engineOnline = false;
  bool _loading = true;
  ScannerSetup? _handoffSetup;

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _ticker=Timer.periodic(const Duration(seconds:30),(_){
      if(mounted && !_loading && !_syncing && _index<2) _syncRemote(silent:true);
    });
  }

  Future<void> _bootstrap() async {
    final s = await EasyTradeApi.loadSettings();
    try { _positions = await EasyTradeApi.loadLots(); }
    catch (_) { _storageOk = false; }

    if (!mounted) return;
    setState(() {
      _settings = s;

      _loading = false;
    });
    await _syncRemote(silent: true);
  }
  int _syncVersion = 0;
  bool _syncing = false;

  String _scanStatus = 'Checking Python server…';
  Timer? _ticker;
  Map<String,dynamic> _prices={};
  @override
  void dispose(){
    _ticker?.cancel();
    super.dispose();
  }
  Future<void> _syncRemote({bool silent = false}) async {
    final version=++_syncVersion;
    final settings=_settings;
    setState((){_syncing=true;if(!silent)_reload++;});
    bool ok=false;
    try {
      if(settings.proxyUrl.isEmpty) throw const FormatException();
      final health=await EasyTradeApi.checkHealth(settings);
      if(!mounted||version!=_syncVersion)return;
      if(!engineReady(health))throw const FormatException();
      ok=true;
      if(health['feed_configured']!=true) throw const FormatException();
      final result=await EasyTradeApi.scan(settings);
      final items=engineRows(result,'setups').map((v)=>ScannerSetup.fromJson(v as Map<String,dynamic>)).toList();
      if(!mounted||version!=_syncVersion)return;
      setState((){
        _engineOnline=true;
        _setups=items;
        _prices=result['prices'] as Map<String,dynamic>;
        _scanStatus='EGX · ${result["symbols"]} stocks · ${DateTime.parse(result["asOf"]).toLocal()}';
      });
    } catch(_){
      if(!mounted||version!=_syncVersion)return;
      setState((){
        _engineOnline=ok; _prices={}; _setups=[];
        _scanStatus=ok?'No fresh price feed. Open Markets for EGX.news.':'Feed unavailable. Markets connects directly to EGX.news.';
      });
    } finally {
      if(mounted&&version==_syncVersion){
        setState(()=>_syncing=false);
        if(!silent)_toast(_prices.isNotEmpty?_scanStatus:_index==1?'Refreshing delayed EGX screener':_index==0?'Showing purchase costs. Live quotes unavailable.':ok ? 'Server connected. EGX prices unavailable.' : 'Connection failed. Check the server URL and app token.');
      }
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Palette.text)),
        backgroundColor: Palette.surfaceAlt,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _persist() async {
    if(!_storageOk){_toast('Storage unavailable. Changes last for this session only.');return;}
    try {await EasyTradeApi.saveLots(_positions);}
    catch(_){if(mounted){setState(()=>_storageOk=false);_toast('Unable to save on this device.');}}
  }
  Future<void> _addPosition(Position p) async {

    setState(() => _positions = [p, ..._positions]);
    _toast('Added ${p.symbol}');
    await _persist();
  }

  Future<void> _deletePosition(String id) async {
    setState(() => _positions = _positions.where((e) => e.id != id).toList());
    await _persist();
  }

  void _sendToRiskDesk(ScannerSetup setup) {
    setState(() {
      _handoffSetup = setup;
      _index = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Palette.accent),
        ),
      );
    }

    final pages = [
      DeskTab(
        openChart:(ticker)=>setState((){_chart=ticker;_index=5;}),
        quotes:_prices,
        settings: _settings,
        positions: [for(final p in _positions) Position.fromJson({...p.toJson(),'currentPrice':_prices[p.symbol]?['close']})],
        engineOnline: false,
        onRefresh: () => _syncRemote(silent: false),
        onAddPosition: _addPosition,
        onDeletePosition: _deletePosition,
      ),
      if (_prices.isEmpty) (_index==1 ? EgyptMarket(key:ValueKey('scan-$_reload'),panel:'scanner') : const SizedBox.shrink()) else ScannerTab(
        setups: _setups,
        engineOnline: _engineOnline,
        onRefresh: () => _syncRemote(silent: false),
        onPlanTrade: _sendToRiskDesk,
      ),
      FeeRiskTab(
        settings: _settings,
        handoffSetup: _handoffSetup,
        onHandoffConsumed: () => _handoffSetup = null,
      ),
      VisionTab(settings: _settings),
      SettingsTab(
        settings: _settings,
        onSaved: (updated) async {
          await EasyTradeApi.saveSettings(updated);
          if (!mounted) return;
          setState(() { _settings = updated; _prices={}; _setups=[]; });
          // Report the connection result after the health check.
          await _syncRemote(silent: false);
        },
      ),
      if (_index == 5) EgyptMarket(key: ValueKey(_chart),panel:_chart) else const SizedBox.shrink(),
      if (_index == 6) const OnlineMarket() else const SizedBox.shrink(),
    ];

    final wide = MediaQuery.sizeOf(context).width >= 880;
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(colors: [Palette.pink, Palette.cream], begin: Alignment.topLeft, end: Alignment.bottomRight),
        )),
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/icon/icon.png',
                  width: 36, height: 36, excludeFromSemantics: true),
            ),
            const SizedBox(width: 10),
            const Text(
              'Easy Trade',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        actions: [
          if (_index == 6) TextButton.icon(onPressed:()=>launchUrl(Uri.parse('https://www.egx.news/en'),mode:LaunchMode.externalApplication),icon:const Icon(Icons.open_in_new,size:16),label:const Text('EGX.news')) else if (_index == 1 && _prices.isEmpty) TextButton(onPressed:()=>launchUrl(Uri.parse("https://www.tradingview.com/markets/stocks-egypt/market-movers-all-stocks/"),mode:LaunchMode.externalApplication),child:const Text("All stocks ↗")) else if (_index == 0 && _prices.isEmpty) const Padding(padding:EdgeInsets.only(right:16),child:Text("EGP")) else if (_index == 5)
            const Padding(padding: EdgeInsets.only(right: 16),child: Text('EGX  /  DELAYED',style: TextStyle(color: Palette.rose,fontSize:11,fontWeight:FontWeight.bold)))
          else Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: () => _syncRemote(silent: false),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _engineOnline
                      ? Palette.surface
                      : Palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _engineOnline ? Palette.accent : Palette.notice,
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _engineOnline ? Palette.accent : Palette.notice,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _syncing ? 'SYNCING' : _engineOnline ? 'CONNECTED' : 'NO SERVER',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: _engineOnline ? Palette.accent : Palette.notice,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(child: Row(children: [
        if (wide) NavigationRail(
          scrollable: true, extended: true, selectedIndex: _index,
          onDestinationSelected: (i) {setState(() => _index = i);if(i<2)_syncRemote(silent:true);},
          backgroundColor: Palette.surface,
          indicatorColor: Palette.pink,
          selectedIconTheme: const IconThemeData(color: Palette.text),
          unselectedIconTheme: const IconThemeData(color: Palette.rose),
          destinations: const [
            NavigationRailDestination(icon: Icon(Icons.dashboard_outlined),label: Text('Portfolio')),
            NavigationRailDestination(icon: Icon(Icons.radar),label: Text('Scanner')),
            NavigationRailDestination(icon: Icon(Icons.calculate_outlined),label: Text('Risk & Fees')),
            NavigationRailDestination(icon: Icon(Icons.auto_awesome_outlined),label: Text('AI Chat')),
            NavigationRailDestination(icon: Icon(Icons.tune),label: Text('Settings')),
            NavigationRailDestination(icon: Icon(Icons.show_chart),label: Text('Charts')),
            NavigationRailDestination(icon: Icon(Icons.public),label: Text('Markets')),
          ],
        ),
        Expanded(child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1024),
          child: Column(children: [
        if (_syncing) const LinearProgressIndicator(minHeight: 2),
        if (_index < 2) Material(
          color: Palette.surfaceAlt,
          child: ListTile(
            leading: Icon(_index==0 ? Icons.account_balance_wallet_outlined : Icons.radar,color:Palette.rose),
            title: Text(_index==0?'Portfolio':_prices.isEmpty?'EGX stock screener':'Python scanner'),
            subtitle: Text(_index==0&&!_storageOk?'Storage unavailable · session only':_prices.isNotEmpty?_scanStatus:
              _index==0?'Holdings saved on this device · tap a ticker for its chart':'TradingView · delayed quotes · custom signals unavailable'),
            trailing: IconButton(tooltip: 'Refresh data', icon: const Icon(Icons.refresh), onPressed: _syncing ? null : () => _syncRemote()),
          )),
        Expanded(child: IndexedStack(index: _index, children: pages)),
          ]),
        ))),
      ])),
      bottomNavigationBar: wide ? null : Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Palette.border, width: 0.8)),
        ),
        child: NavigationBar(
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          selectedIndex: _index,
          onDestinationSelected: (i) {setState(() => _index = i);if(i<2)_syncRemote(silent:true);},
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded),
              label: 'Desk',
            ),
            NavigationDestination(
              icon: Icon(Icons.radar_outlined),
              selectedIcon: Icon(Icons.radar_rounded),
              label: 'Scan',
            ),
            NavigationDestination(
              icon: Icon(Icons.calculate_outlined),
              selectedIcon: Icon(Icons.calculate_rounded),
              label: 'Risk',
            ),
            NavigationDestination(
              icon: Icon(Icons.document_scanner_outlined),
              selectedIcon: Icon(Icons.document_scanner_rounded),
              label: 'AI Chat',
            ),
            NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(Icons.tune_rounded),
              label: 'Settings',
            ),
            NavigationDestination(icon: Icon(Icons.show_chart),label: 'Charts'),
            NavigationDestination(icon:Icon(Icons.public),label:'Markets'),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// TAB 1: DESK (Portfolio / Positions)
// ---------------------------------------------------------------------------
class DeskTab extends StatelessWidget {
  final ValueChanged<String> openChart;
  final Map<String,dynamic> quotes;
  final AppSettings settings;
  final List<Position> positions;
  final bool engineOnline;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Position) onAddPosition;
  final Future<void> Function(String) onDeletePosition;

  const DeskTab({
    required this.openChart,
    required this.quotes,
    super.key,
    required this.settings,
    required this.positions,
    required this.engineOnline,
    required this.onRefresh,
    required this.onAddPosition,
    required this.onDeletePosition,
  });

  void _openNewPositionSheet(BuildContext context) {
    final symCtrl = TextEditingController();
    final sharesCtrl = TextEditingController();
    final entryCtrl = TextEditingController();

    final stopCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    String settlement = 'T1/T2';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Log EGX Position',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: symCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration:
                            const InputDecoration(labelText: 'Symbol (e.g. COMI)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: sharesCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Shares'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: entryCtrl,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'Entry (EGP)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: stopCtrl,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Stop Loss'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: targetCtrl,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'Take Profit'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'T0', label: Text('T0 Intraday')),
                    ButtonSegment(value: 'T1/T2', label: Text('T1/T2 Swing')),
                  ],
                  selected: {settlement},
                  onSelectionChanged: (v) =>
                      setSheetState(() => settlement = v.first),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    final sym = symCtrl.text.trim().toUpperCase();
                    final shares = int.tryParse(sharesCtrl.text) ?? 0;
                    final entry = double.tryParse(entryCtrl.text) ?? 0;
                    final last=(quotes[sym]?['close'] as num?)?.toDouble();
                    if (!RegExp(r'^[A-Z][A-Z0-9._]{0,17}$').hasMatch(sym) || shares <= 0 || !positive(entryCtrl.text) ||
                        [stopCtrl,targetCtrl].any((field)=>field.text.isNotEmpty && !positive(field.text))) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Check the symbol, quantity and prices.')));
                      return;
                    }
                    onAddPosition(Position(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      symbol: sym,
                      name: sym,
                      shares: shares,
                      entryPrice: entry,
                      currentPrice: last ?? 0,
                      stopLoss: double.tryParse(stopCtrl.text) ?? entry * 0.96,
                      takeProfit:
                          double.tryParse(targetCtrl.text) ?? entry * 1.08,
                      settlement: settlement,
                    ));
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Save Position'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final complete=positions.isNotEmpty && positions.every((p)=>quotes.containsKey(p.symbol));
    final deployed = positions.fold<double>(0, (s, p) => s + (complete?p.marketValue:p.costBasis));
    final pnl = positions.fold<double>(0, (s, p) => s + p.unrealizedPnl);
    final cost = positions.fold<double>(0, (s, p) => s + p.costBasis);
    final pnlPct = cost > 0 ? (pnl / cost) * 100 : 0.0;
    final exposurePct =
        settings.accountEquity > 0 ? (deployed / settings.accountEquity) * 100 : 0.0;

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: Palette.accent,
      backgroundColor: Palette.surfaceAlt,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          _Box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      complete?'MARKET VALUE':'TOTAL COST',
                      style: TextStyle(
                        fontSize: 11,
                        color: Palette.muted,
                        letterSpacing: 0.9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${exposurePct.toStringAsFixed(1)}% of equity',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Palette.info,
                        fontWeight: FontWeight.w600,
                        fontFeatures: _tabNums,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${deployed.toStringAsFixed(2)} EGP',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    fontFeatures: _tabNums,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _MiniKpi(
                      label: 'Unrealized P&L',
                      value: !complete?'Unavailable':
                          '${pnl >= 0 ? '+' : ''}${pnl.toStringAsFixed(2)} (${pnlPct >= 0 ? '+' : ''}${pnlPct.toStringAsFixed(2)}%)',
                      color: !complete ? Palette.muted : pnl >= 0 ? Palette.accent : Palette.loss,
                    ),
                    const SizedBox(width: 12),
                    _MiniKpi(
                      label: 'Open Positions',
                      value: '${positions.length}',
                      color: Palette.text,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (!complete)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Palette.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Palette.border),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: Palette.notice),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Total cost uses your entry prices. Market value and P&L need a current quote for every holding.',
                      style: TextStyle(fontSize: 12, color: Palette.text),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Active Positions',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              TextButton.icon(
                onPressed: () => _openNewPositionSheet(context),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add holding'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if(positions.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:18),child:Text('Add your first holding with its ticker, share count and entry price. No orders are sent.')),
          ...positions.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Box(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Flexible(child:TextButton(onPressed:()=>openChart(p.symbol),child:Text(p.symbol,maxLines:1,overflow:TextOverflow.ellipsis))),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cost ${p.costBasis.toStringAsFixed(2)} EGP',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                '${p.shares} sh • ${p.settlement}',
                                style: const TextStyle(
                                    fontSize: 11.5, color: Palette.muted),
                              ),
                            ],
                          ),
                        ),
                        if(quotes.containsKey(p.symbol)) Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${p.unrealizedPnl >= 0 ? '+' : ''}${p.unrealizedPnl.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                fontFeatures: _tabNums,
                                color: p.unrealizedPnl >= 0
                                    ? Palette.accent
                                    : Palette.loss,
                              ),
                            ),
                            Text(
                              '${p.unrealizedPct >= 0 ? '+' : ''}${p.unrealizedPct.toStringAsFixed(2)}%',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontFeatures: _tabNums,
                                color: p.unrealizedPnl >= 0
                                    ? Palette.accent
                                    : Palette.loss,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close,
                              size: 16, color: Palette.muted),
                          tooltip: 'Remove',
                          onPressed: engineOnline ? null : () => onDeletePosition(p.id),
                        ),
                      ],
                    ),
                    const Divider(color: Palette.border, height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _LevelPill('Entry', p.entryPrice.toStringAsFixed(2),
                            Palette.text),
                        _LevelPill('Last', quotes.containsKey(p.symbol)?p.currentPrice.toStringAsFixed(2):'—',
                            Palette.info),
                        _LevelPill('Stop', p.stopLoss.toStringAsFixed(2),
                            Palette.loss),
                        _LevelPill('Target', p.takeProfit.toStringAsFixed(2),
                            Palette.accent),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// TAB 2: SCANNER RADAR
// ---------------------------------------------------------------------------
class ScannerTab extends StatefulWidget {
  final List<ScannerSetup> setups;
  final bool engineOnline;
  final Future<void> Function() onRefresh;
  final void Function(ScannerSetup) onPlanTrade;

  const ScannerTab({
    super.key,
    required this.setups,
    required this.engineOnline,
    required this.onRefresh,
    required this.onPlanTrade,
  });

  @override
  State<ScannerTab> createState() => _ScannerTabState();
}

class _ScannerTabState extends State<ScannerTab> {
  String _filter = 'ALL';
  static const _filters = ['ALL', 'BREAKOUT', 'RECLAIM', 'BOUNCE'];

  @override
  Widget build(BuildContext context) {
    final visible = _filter == 'ALL'
        ? widget.setups
        : widget.setups.where((s) => s.setupType == _filter).toList();

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: Palette.accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _filters.map((f) {
                final active = f == _filter;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: active,
                    onSelected: (_) => setState(() => _filter = f),
                    selectedColor: Palette.surfaceAlt,
                    labelStyle: TextStyle(
                      color: active ? Palette.accent : Palette.muted,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    side: BorderSide(
                      color: active ? Palette.accent : Palette.border,
                    ),
                    backgroundColor: Palette.surface,
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          if(visible.isEmpty) const Text('No matching signals in the current scan.'),
          ...visible.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Box(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          s.symbol,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Palette.surfaceAlt,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            s.setupType,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Palette.info,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'R:R 1:${s.rr.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Palette.accent,
                            fontFeatures: _tabNums,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.note,
                      style: const TextStyle(
                          fontSize: 12.5, color: Palette.muted),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _LevelPill('Entry', s.entry.toStringAsFixed(2),
                            Palette.text),
                        _LevelPill('Stop', s.stopLoss.toStringAsFixed(2),
                            Palette.loss),
                        _LevelPill('Target', s.target.toStringAsFixed(2),
                            Palette.accent),
                        _LevelPill('Vol / 5d', '${s.confidence.toStringAsFixed(2)}x',
                            Palette.notice),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => widget.onPlanTrade(s),
                        icon: const Icon(Icons.arrow_forward, size: 16),
                        label: const Text('Load in Risk & Fee Desk'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// TAB 3: EGX 2026 FEE & RISK DESK
// ---------------------------------------------------------------------------
class FeeRiskTab extends StatefulWidget {
  final AppSettings settings;
  final ScannerSetup? handoffSetup;
  final VoidCallback onHandoffConsumed;

  const FeeRiskTab({
    super.key,
    required this.settings,
    required this.handoffSetup,
    required this.onHandoffConsumed,
  });

  @override
  State<FeeRiskTab> createState() => _FeeRiskTabState();
}

class _FeeRiskTabState extends State<FeeRiskTab> {
  final _orderValueCtrl = TextEditingController(text: '5000');
  final _txCountCtrl = TextEditingController(text: '1');
  final _equityCtrl = TextEditingController();
  final _riskPctCtrl = TextEditingController();
  final _entryCtrl = TextEditingController(text: '50');
  final _stopCtrl = TextEditingController(text: '48');
  final _targetCtrl = TextEditingController(text: '55');
  bool _isT0 = false;
  bool _waived = false;

  @override
  void initState() {
    super.initState();
    _equityCtrl.text = widget.settings.accountEquity.toString();
    _riskPctCtrl.text = widget.settings.defaultRiskPct.toString();
    _waived = widget.settings.traderPlanWaived;
  }

  @override
  void didUpdateWidget(covariant FeeRiskTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings) {
      _equityCtrl.text = widget.settings.accountEquity.toString();
      _riskPctCtrl.text = widget.settings.defaultRiskPct.toString();
      _waived = widget.settings.traderPlanWaived;
    }
    final setup = widget.handoffSetup;
    if (setup != null) {
      _entryCtrl.text = setup.entry.toStringAsFixed(2);
      _stopCtrl.text = setup.stopLoss.toStringAsFixed(2);
      _targetCtrl.text = setup.target.toStringAsFixed(2);
      widget.onHandoffConsumed();
    }
  }

  @override
  void dispose() {
    _orderValueCtrl.dispose();
    _txCountCtrl.dispose();
    _equityCtrl.dispose();
    _riskPctCtrl.dispose();
    _entryCtrl.dispose();
    _stopCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  void _load5000Example() {
    setState(() {
      _orderValueCtrl.text = '5000';
      _txCountCtrl.text = '1';
      _isT0 = false;
      _waived = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final valid = validPlan(_equityCtrl.text, _riskPctCtrl.text, _entryCtrl.text, _stopCtrl.text, _targetCtrl.text, _txCountCtrl.text);
    final feesOk = positive(_orderValueCtrl.text) && fills(_txCountCtrl.text);
    final val = double.tryParse(_orderValueCtrl.text) ?? 0;
    final tx = int.tryParse(_txCountCtrl.text) ?? 1;
    final fee = !feesOk ? null : EgxFeeBreakdown.calculate(
      orderValue: val,
      isSameDayT0: _isT0,
      brokerageWaived: _waived,
      transactions: tx,
    );

    final plan = !valid ? null : RiskPlan.compute(
      accountEquity: double.parse(_equityCtrl.text),
      riskPct: double.parse(_riskPctCtrl.text),
      entry: double.parse(_entryCtrl.text),
      stopLoss: double.parse(_stopCtrl.text),
      target: double.parse(_targetCtrl.text),
      isSameDayT0: _isT0,
      brokerageWaived: _waived,
      transactions: tx,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        _Box(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '2026 EGX Order Fee Calculator',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  TextButton(
                    onPressed: _load5000Example,
                    child: const Text('5,000 EGP Test'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _orderValueCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration:
                          const InputDecoration(labelText: 'Order Value (EGP)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _txCountCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Fills'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('T1/T2 (0.05%)')),
                  ButtonSegment(value: true, label: Text('T0 Same-Day (0.025%)')),
                ],
                selected: {_isT0},
                onSelectionChanged: (v) => setState(() => _isT0 = v.first),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Waived brokerage (Thndr Trader plan)',
                  style: TextStyle(fontSize: 13),
                ),
                value: _waived,
                onChanged: (v) => setState(() => _waived = v),
              ),
              const Divider(color: Palette.border),
              if (fee == null) const Text('Enter a positive order value and whole fill count.', style: TextStyle(color: Palette.notice)) else ...[
              _FeeRow('Brokerage fixed (2 EGP)', fee.fixedBrokerage),
              _FeeRow('Brokerage variable (0.1%)', fee.variableBrokerage),
              _FeeRow('EGX fee (0.01%)', fee.egxFee),
              _FeeRow('MCDR fee (0.01%)', fee.mcdrFee),
              _FeeRow('FRA fee (0.005%/tx, min 1 EGP)', fee.fraFee),
              _FeeRow('Risk insurance (0.005%)', fee.riskInsuranceFee),
              _FeeRow(
                _isT0
                    ? 'Stamp duty / Damgha (0.025% final)'
                    : 'Stamp duty / Damgha (0.05%)',
                fee.stampDutyFinal,
              ),
              const Divider(color: Palette.border),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'TOTAL ORDER FEES',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                  Text(
                    '${fee.totalFee.toStringAsFixed(2)} EGP (${fee.effectiveRatePct.toStringAsFixed(3)}%)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: Palette.accent,
                      fontFeatures: _tabNums,
                    ),
                  ),
                ],
              ),
              if (_isT0)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Note: Buy orders collect 0.05% Damgha upfront; ~${fee.t0RefundEstimate.toStringAsFixed(2)} EGP is refunded post-session on T0 sells.',
                    style:
                        const TextStyle(fontSize: 11.5, color: Palette.notice),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Box(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Position Sizer & Net R:R Desk',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _equityCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration:
                          const InputDecoration(labelText: 'Equity (EGP)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _riskPctCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Risk (%)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _entryCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Entry'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _stopCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Stop'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _targetCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Target'),
                    ),
                  ),
                ],
              ),
              const Divider(color: Palette.border, height: 22),
              if (plan == null) const Text('Enter positive equity, risk up to 100% and a valid fill count. For a long position use stop < entry < target.', style: TextStyle(color: Palette.notice)) else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MiniKpi(
                      label: 'Max Shares',
                      value: '${plan.shares}',
                      color: Palette.text),
                  _MiniKpi(
                      label: 'Order Value',
                      value: '${plan.orderValue.toStringAsFixed(0)} EGP',
                      color: Palette.info),
                  _MiniKpi(
                    label: 'Net R:R',
                    value: '1:${plan.netRR.toStringAsFixed(2)}',
                    color: plan.netRR >= 2.0 ? Palette.accent : Palette.notice,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _FeeRow('Net risk (incl. round-trip fees)', plan.netRiskEgp,
                  color: Palette.loss),
              _FeeRow('Net reward (after fees)', plan.netRewardEgp,
                  color: Palette.accent),
              _FeeRow('Break-even exit price', plan.breakevenPrice,
                  color: Palette.info),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// TAB 4: CHART VISION BRIDGE
// ---------------------------------------------------------------------------
class VisionTab extends StatefulWidget {
  final AppSettings settings;
  const VisionTab({super.key, required this.settings});

  @override
  State<VisionTab> createState() => _VisionTabState();
}

class _VisionTabState extends State<VisionTab> {
  final _picker = ImagePicker();
  final _notesCtrl = TextEditingController();
  String _timeframe = '15m';
  Uint8List? _image;
  bool _analyzing = false;
  Map<String, dynamic>? _result;
  String? _error;

  Future<void> _pick(ImageSource source) async {
    if (_analyzing) return;
    Uint8List? file;
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 85);
      if (picked == null) return;
      file = await picked.readAsBytes();
    } catch (_) {
      if (mounted) setState(() => _error = 'Check camera or gallery permissions.');
      return;
    }
    if (!mounted || file == null) return;
    setState(() {
      _image = file;
      _result = null;
      _error = null;
    });
  }

  Future<void> _analyze() async {
    if (_image == null) return;
    setState(() {
      _analyzing = true;
      _error = null;
      _result = null;
    });
    try {
      final res = await EasyTradeApi.analyzeChartImage(
        settings: widget.settings,
        imageBytes: _image!,
        timeframe: _timeframe,
        notes: _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() => _result = res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        AssistantPanel(
          key: ValueKey((widget.settings,_image,_result)),
          settings: widget.settings,
          summary: _result?['source'] == 'gemini' ? _result!['summary'].toString() : '',
        ),
        const SizedBox(height: 16),
        _Box(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Chart review',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Crop out account details. Analyze sends the screenshot and notes through your proxy to Gemini.',
                style: TextStyle(fontSize: 12.5, color: Palette.muted),
              ),
              const SizedBox(height: 12),
              if (_image != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    _image!,
                    height: 260,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Text("Choose a PNG, JPEG or WebP image."),
                  ),
                )
              else
                Container(
                  height: 130,
                  decoration: BoxDecoration(
                    color: Palette.surfaceAlt,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Palette.border),
                  ),
                  child: const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined,
                            size: 32, color: Palette.muted),
                        SizedBox(height: 6),
                        Text('No screenshot selected',
                            style:
                                TextStyle(fontSize: 12, color: Palette.muted)),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _analyzing ? null : () => _pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 17),
                      label: const Text('Gallery'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _analyzing ? null : () => _pick(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 17),
                      label: const Text('Camera'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  DropdownButton<String>(
                    value: _timeframe,
                    dropdownColor: Palette.surfaceAlt,
                    items: const ['5m', '15m', '1h', '4h', '1D']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _timeframe = v);
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Optional context (ticker / bias)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: (_image == null || _analyzing) ? null : _analyze,
                icon: _analyzing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Palette.bg),
                      )
                    : const Icon(Icons.auto_awesome, size: 17),
                label: Text(_analyzing ? 'Analyzing...' : 'Analyze Chart'),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _Box(
            child: Text(
              'Proxy error: $_error',
              style: const TextStyle(color: Palette.loss, fontSize: 12.5),
            ),
          ),
        ],
        if (_result != null) ...[
          const SizedBox(height: 12),
          _Box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Analysis Result',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Palette.accent),
                ),
                const SizedBox(height: 8),
                Text(
                  (_result!['summary'] ?? _result.toString()).toString(),
                  style: const TextStyle(fontSize: 13, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// TAB 5: SETTINGS
// ---------------------------------------------------------------------------
class SettingsTab extends StatefulWidget {
  final AppSettings settings;
  final Future<void> Function(AppSettings) onSaved;


  const SettingsTab({
    super.key,
    required this.settings,
    required this.onSaved,

  });

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  late TextEditingController _proxyCtrl;
  late TextEditingController _tokenCtrl;
  late TextEditingController _equityCtrl;
  late TextEditingController _riskCtrl;
  late bool _waived;

  @override
  void initState() {
    super.initState();
    _proxyCtrl = TextEditingController(text: widget.settings.proxyUrl);
    _tokenCtrl = TextEditingController(text: widget.settings.apiToken);
    _equityCtrl = TextEditingController(
        text: widget.settings.accountEquity.toString());
    _riskCtrl = TextEditingController(
        text: widget.settings.defaultRiskPct.toString());
    _waived = widget.settings.traderPlanWaived;
  }

  @override
  void dispose() {
    _proxyCtrl.dispose();
    _tokenCtrl.dispose();
    _equityCtrl.dispose();
    _riskCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        _Box(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Server and Gemini',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Use your trusted HTTPS server on mobile. EGX works independently. Never enter a Gemini key here.',
                style: TextStyle(fontSize: 12, color: Palette.muted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _proxyCtrl,
                decoration: const InputDecoration(
                    labelText: 'Python server URL'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _tokenCtrl,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'API Token (required for cloud)'),
              ),
              const SizedBox(height: 16),
              const Text(
                'Account Defaults',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _equityCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Equity (EGP)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _riskCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Default Risk (%)'),
                    ),
                  ),
                ],
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Default to waived brokerage',
                    style: TextStyle(fontSize: 13)),
                value: _waived,
                onChanged: (v) => setState(() => _waived = v),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () {
                  if (!validBudget(_equityCtrl.text, _riskCtrl.text)) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter positive equity and risk above 0% and up to 100%.')));
                    return;
                  }
                  widget.onSaved(AppSettings(
                    proxyUrl: _proxyCtrl.text.trim(),
                    apiToken: _tokenCtrl.text.trim(),
                    accountEquity:
                        double.parse(_equityCtrl.text),
                    defaultRiskPct: double.parse(_riskCtrl.text),
                    traderPlanWaived: _waived,
                  ));
                },
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save & Test Connection'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// REUSABLE UI PRIMITIVES
// ---------------------------------------------------------------------------
class _Box extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const _Box({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Palette.border, width: 1),
      ),
      child: child,
    );
  }
}

class _MiniKpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniKpi({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11, color: Palette.muted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: color,
              fontFeatures: _tabNums,
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelPill extends StatelessWidget {
  final String label;
  final String val;
  final Color color;
  const _LevelPill(this.label, this.val, this.color);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 10.5, color: Palette.muted)),
        Text(
          val,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: _tabNums,
          ),
        ),
      ],
    );
  }
}

class _FeeRow extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  const _FeeRow(this.label, this.value, {this.color = Palette.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(fontSize: 12.5, color: Palette.muted)),
          ),
          Text(
            '${value.toStringAsFixed(2)} EGP',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: color,
              fontFeatures: _tabNums,
            ),
          ),
        ],
      ),
    );
  }
}
