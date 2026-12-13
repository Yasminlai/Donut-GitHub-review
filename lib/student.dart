part of 'main.dart';

String formatMeetup(DateTime time) {
  final local = time.toLocal();
  String pad(int value) => value.toString().padLeft(2, '0');
  return "${local.year}-${pad(local.month)}-${pad(local.day)}  ${pad(local.hour)}:${pad(local.minute)}";
}

DateTime? parseMeetupTime(dynamic raw) {
  if (raw == null) return null;
  final text = raw.toString().replaceFirst(' ', 'T');
  return DateTime.tryParse(text.endsWith('Z') ? text : '${text}Z')?.toLocal();
}

Future<DateTime?> chooseMeetup(
  BuildContext context, [
  DateTime? current,
]) async {
  final now = DateTime.now();
  final initial = current != null && current.isAfter(now)
      ? current
      : now.add(const Duration(hours: 1));
  final day = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: now.add(const Duration(days: 365)),
  );
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null || !context.mounted) return null;
  final result = DateTime(day.year, day.month, day.day, time.hour, time.minute);
  if (!result.isAfter(DateTime.now())) {
    notice(context, 'Choose a future meetup date and time.');
    return null;
  }
  return result;
}

class ListingFilters {
  const ListingFilters({
    this.category = 'All',
    this.condition = 'All',
    this.min,
    this.max,
  });
  final String category;
  final String condition;
  final double? min;
  final double? max;
}

class ListingFilterSheet extends StatefulWidget {
  const ListingFilterSheet({
    super.key,
    required this.initial,
    required this.priceLimit,
    this.categoryOptions = categories,
  });
  final ListingFilters initial;
  final double priceLimit;
  final List<String> categoryOptions;
  @override
  State<ListingFilterSheet> createState() => _ListingFilterSheetState();
}

class _ListingFilterSheetState extends State<ListingFilterSheet> {
  late String category = widget.initial.category;
  late String condition = widget.initial.condition;
  late RangeValues prices = RangeValues(
    (widget.initial.min ?? 0).clamp(0, widget.priceLimit),
    (widget.initial.max ?? widget.priceLimit).clamp(0, widget.priceLimit),
  );

  void apply() {
    Navigator.pop(
      context,
      ListingFilters(
        category: category,
        condition: condition,
        min: prices.start <= 0 ? null : prices.start,
        max: prices.end >= widget.priceLimit ? null : prices.end,
      ),
    );
  }

  void reset() => setState(() {
    category = 'All';
    condition = 'All';
    prices = RangeValues(0, widget.priceLimit);
  });

  Widget choices(
    List<String> options,
    String selected,
    ValueChanged<String> onSelected,
  ) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final option in options)
        ChoiceChip(
          label: Text(option),
          selected: option == selected,
          showCheckmark: false,
          selectedColor: lavender,
          labelStyle: TextStyle(
            color: option == selected ? purple : ink,
            fontWeight: option == selected ? FontWeight.w700 : FontWeight.w500,
          ),
          side: BorderSide(
            color: option == selected ? purple : const Color(0xffd8dae1),
          ),
          onSelected: (_) => setState(() => onSelected(option)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SizedBox(
      height:
          (MediaQuery.sizeOf(context).height -
              MediaQuery.viewInsetsOf(context).bottom) *
          .88,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 16, 8),
            child: Row(
              children: [
                const Expanded(child: Heading('Filters', size: 24)),
                IconButton(
                  tooltip: 'Close filters',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('filter-options'),
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                const Heading('Category', size: 17),
                const SizedBox(height: 10),
                choices(
                  ['All', ...widget.categoryOptions],
                  category,
                  (value) => category = value,
                ),
                const SizedBox(height: 24),
                const Heading('Condition', size: 17),
                const SizedBox(height: 10),
                choices(
                  const [
                    'All',
                    'New',
                    'Used: Like New',
                    'Used: Good',
                    'Used: Fair',
                  ],
                  condition,
                  (value) => condition = value,
                ),
                const SizedBox(height: 24),
                const Heading('Price (RM)', size: 17),
                const SizedBox(height: 10),
                RangeSlider(
                  key: const ValueKey('filter-price-range'),
                  min: 0,
                  max: widget.priceLimit,
                  values: prices,
                  activeColor: purple,
                  labels: RangeLabels(
                    'RM ${prices.start.toStringAsFixed(2)}',
                    prices.end >= widget.priceLimit
                        ? 'No maximum'
                        : 'RM ${prices.end.toStringAsFixed(2)}',
                  ),
                  onChanged: (values) => setState(
                    () => prices = RangeValues(
                      (values.start * 100).roundToDouble() / 100,
                      (values.end * 100).roundToDouble() / 100,
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'RM ${prices.start.toStringAsFixed(2)}',
                      style: const TextStyle(color: muted),
                    ),
                    Text(
                      prices.end >= widget.priceLimit
                          ? 'No maximum'
                          : 'RM ${prices.end.toStringAsFixed(2)}',
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'The slider adjusts to the highest available listing price.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: apply,
                    style: FilledButton.styleFrom(
                      backgroundColor: purple,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 50),
                    ),
                    child: const Text('Apply Filters'),
                  ),
                  TextButton(onPressed: reset, child: const Text('Reset')),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class ReuseStatisticsCard extends StatefulWidget {
  const ReuseStatisticsCard({super.key, required this.api, this.admin = false});
  final Api api;
  final bool admin;

  @override
  State<ReuseStatisticsCard> createState() => _ReuseStatisticsCardState();
}

class _ReuseStatisticsCardState extends State<ReuseStatisticsCard> {
  late Future<RowData> data;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    data = widget.api
        .call('/reuse-statistics')
        .then((result) => result as RowData);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = widget.admin ? adminBlue : purple;
    return Container(
      key: const ValueKey('reuse-statistics-card'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: dark ? const Color(0xff1b2634) : Colors.white,
        borderRadius: BorderRadius.circular(widget.admin ? 14 : 20),
        border: Border.all(
          color: dark ? Colors.white12 : const Color(0xffe4e9ee),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.eco_outlined, color: accent),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'Reuse Statistics',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'About reuse statistics',
                visualDensity: VisualDensity.compact,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('About these statistics'),
                    content: const SingleChildScrollView(
                      child: Text(
                        'Community activity counts completed purchases with valid listing and account records, and two items for each exchange finished by both users. Incomplete historical transactions are excluded. Repeated transfers count again. Monthly trends use completion dates; older records without a completion date are not included. Categories include completed purchases only. These figures do not measure waste saved.',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
                icon: Icon(Icons.info_outline_rounded, color: accent, size: 20),
              ),
              IconButton(
                tooltip: 'Refresh reuse statistics',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(load),
                icon: Icon(Icons.refresh_rounded, color: accent, size: 20),
              ),
            ],
          ),
          const Text(
            'All-time community activity',
            style: TextStyle(color: muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          FutureBuilder<RowData>(
            future: data,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return const Text(
                  'Could not load statistics. Tap refresh to try again.',
                  style: TextStyle(color: muted),
                );
              }
              final stats = snapshot.data!;
              final purchases =
                  (stats['completedTransactions'] as num?)?.toInt() ?? 0;
              final exchanges = (stats['exchangedItems'] as num?)?.toInt() ?? 0;
              final total = purchases + exchanges;
              final purchaseColor = widget.admin ? adminBlue : purple;
              const exchangeColor = Color(0xff48b997);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Item transfers by type',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: SizedBox(
                      width: 170,
                      height: 170,
                      child: Semantics(
                        label:
                            'Item transfers: $purchases completed purchases and $exchanges exchanged items',
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _ReuseRingPainter(
                                  purchases,
                                  exchanges,
                                  purchaseColor,
                                  exchangeColor,
                                ),
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$total',
                                  key: const ValueKey('reuse-total'),
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const Text(
                                  'transfers',
                                  style: TextStyle(color: muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _reuseLegend(
                    'Completed purchases',
                    purchases,
                    total,
                    purchaseColor,
                  ),
                  const SizedBox(height: 8),
                  _reuseLegend(
                    'Exchanged items',
                    exchanges,
                    total,
                    exchangeColor,
                  ),
                  if (total == 0) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'No completed activity yet.',
                      style: TextStyle(color: muted),
                    ),
                  ],
                  const SizedBox(height: 10),
                  const Text(
                    'item transfers recorded',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${stats['completedTransactions'] ?? 0} completed purchases · ${stats['exchangedItems'] ?? 0} exchanged items',
                    style: const TextStyle(color: muted, fontSize: 13),
                  ),
                  if (widget.admin &&
                      (stats['incompleteTransactions'] as num? ?? 0) > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${stats['incompleteTransactions']} incomplete historical transactions excluded',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                  if (!widget.admin && stats['personal'] is Map) ...[
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 14),
                    _PersonalReuseStats(
                      data: Map<String, dynamic>.from(stats['personal'] as Map),
                      accent: accent,
                    ),
                  ],
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 14),
                  _MonthlyReuseChart(
                    rows: _reuseRows(stats['monthly']),
                    accent: purchaseColor,
                    exchangeColor: exchangeColor,
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 14),
                  _ReuseCategoryChart(rows: _reuseRows(stats['categories'])),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

List<RowData> _reuseRows(dynamic value) => value is List
    ? value
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList()
    : [];

class _PersonalReuseStats extends StatelessWidget {
  const _PersonalReuseStats({required this.data, required this.accent});
  final RowData data;
  final Color accent;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'My Reuse Activity',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      const Text(
        'Your completed activity',
        style: TextStyle(color: muted, fontSize: 12),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          for (final (key, label) in [
            ('bought', 'Bought'),
            ('sold', 'Sold'),
            ('exchanged', 'Exchanged'),
          ])
            Expanded(
              child: Column(
                children: [
                  Text(
                    '${data[key] ?? 0}',
                    style: TextStyle(
                      color: accent,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}

class _MonthlyReuseChart extends StatelessWidget {
  const _MonthlyReuseChart({
    required this.rows,
    required this.accent,
    required this.exchangeColor,
  });
  final List<RowData> rows;
  final Color accent, exchangeColor;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = List.generate(
      6,
      (i) => DateTime(now.year, now.month - 5 + i),
    );
    final byMonth = {for (final row in rows) '${row['month_key']}': row};
    final numbers = months.map((month) {
      final key = '${month.year}-${month.month.toString().padLeft(2, '0')}';
      final row = byMonth[key] ?? {};
      return (
        (row['purchases'] as num?)?.toInt() ?? 0,
        (row['exchanged_items'] as num?)?.toInt() ?? 0,
      );
    }).toList();
    final highest = numbers.fold<int>(
      0,
      (max, item) => math.max(max, item.$1 + item.$2),
    );
    const monthLabels = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Monthly Reuse Trends',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'Last 6 months · by completion date',
          style: TextStyle(color: muted, fontSize: 12),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < months.length; i++)
                Expanded(
                  child: Semantics(
                    label:
                        '${monthLabels[months[i].month - 1]} ${months[i].year}: ${numbers[i].$1} purchases, ${numbers[i].$2} exchanged items',
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '${numbers[i].$1 + numbers[i].$2}',
                          style: const TextStyle(fontSize: 11, color: muted),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 95,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: SizedBox(
                              width: 19,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Container(
                                    height: highest == 0
                                        ? 0
                                        : 90 * numbers[i].$2 / highest,
                                    color: exchangeColor,
                                  ),
                                  Container(
                                    height: highest == 0
                                        ? 0
                                        : 90 * numbers[i].$1 / highest,
                                    color: accent,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          monthLabels[months[i].month - 1],
                          style: const TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 5,
          children: [
            _reuseKey('Purchases', accent),
            _reuseKey('Exchanged items', exchangeColor),
          ],
        ),
        if (highest == 0)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'No completed activity in this period.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

Widget _reuseKey(String label, Color color) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
    const SizedBox(width: 6),
    Text(label, style: const TextStyle(color: muted, fontSize: 12)),
  ],
);

class _ReuseCategoryChart extends StatelessWidget {
  const _ReuseCategoryChart({required this.rows});
  final List<RowData> rows;
  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xff7657ee),
      Color(0xfff69a31),
      Color(0xffffc63d),
      Color(0xff62bd91),
      Color(0xff4eb7cb),
      Color(0xffef7595),
      Color(0xff8295de),
    ];
    final entries = rows
        .map(
          (row) => (
            value(row, 'category'),
            (row['item_count'] as num?)?.toInt() ?? 0,
          ),
        )
        .where((entry) => entry.$2 > 0)
        .toList();
    final total = entries.fold<int>(0, (sum, entry) => sum + entry.$2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Completed Purchases by Category',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'All-time community purchases',
          style: TextStyle(color: muted, fontSize: 12),
        ),
        if (total == 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'No completed purchases yet.',
                style: TextStyle(color: muted),
              ),
            ),
          )
        else ...[
          const SizedBox(height: 20),
          Center(
            child: SizedBox(
              width: 170,
              height: 170,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _CategoryChartPainter(
                        values: entries.map((e) => e.$2).toList(),
                        colors: List.generate(
                          entries.length,
                          (i) => colors[i % colors.length],
                        ),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$total',
                        style: const TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        'purchases',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          for (var i = 0; i < entries.length; i++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    entries[i].$1,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${entries[i].$2} · ${(entries[i].$2 * 100 / total).toStringAsFixed(0)}%',
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: entries[i].$2 / total,
                minHeight: 6,
                color: colors[i % colors.length],
                backgroundColor: colors[i % colors.length].withValues(
                  alpha: .12,
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ],
    );
  }
}

Widget _reuseLegend(String label, int count, int total, Color color) => Row(
  children: [
    Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
    const SizedBox(width: 8),
    Expanded(child: Text(label)),
    Text(
      '$count · ${total == 0 ? 0 : (count * 100 / total).round()}%',
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
  ],
);

class _ReuseRingPainter extends CustomPainter {
  _ReuseRingPainter(
    this.purchases,
    this.exchanges,
    this.purchaseColor,
    this.exchangeColor,
  );
  final int purchases, exchanges;
  final Color purchaseColor, exchangeColor;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(15);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 24;
    final total = purchases + exchanges;
    if (total == 0) {
      canvas.drawArc(
        rect,
        0,
        2 * math.pi,
        false,
        paint..color = const Color(0xffe7e8ee),
      );
      return;
    }
    final purchaseSweep = 2 * math.pi * purchases / total;
    if (purchases > 0)
      canvas.drawArc(
        rect,
        -math.pi / 2,
        purchaseSweep,
        false,
        paint..color = purchaseColor,
      );
    if (exchanges > 0)
      canvas.drawArc(
        rect,
        -math.pi / 2 + purchaseSweep,
        2 * math.pi * exchanges / total,
        false,
        paint..color = exchangeColor,
      );
  }

  @override
  bool shouldRepaint(covariant _ReuseRingPainter old) =>
      purchases != old.purchases ||
      exchanges != old.exchanges ||
      purchaseColor != old.purchaseColor ||
      exchangeColor != old.exchangeColor;
}

class StudentRecordsPage extends StatefulWidget {
  const StudentRecordsPage({super.key, required this.api, required this.user});
  final Api api;
  final RowData user;
  @override
  State<StudentRecordsPage> createState() => _StudentRecordsPageState();
}

class _StudentRecordsPageState extends State<StudentRecordsPage> {
  int refreshVersion = 0;
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      children: [
        sectionHeader(
          'Records',
          Icons.receipt_long,
          purple,
          () => setState(() => refreshVersion++),
        ),
        const TabBar(
          labelColor: purple,
          unselectedLabelColor: muted,
          indicatorColor: purple,
          tabs: [
            Tab(text: 'Purchase Request'),
            Tab(text: 'Reuse Statistics'),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [
              Records(
                key: ValueKey('records-$refreshVersion'),
                api: widget.api,
                user: widget.user,
                showHeader: false,
              ),
              ListView(
                key: ValueKey('reuse-$refreshVersion'),
                padding: const EdgeInsets.all(20),
                children: [ReuseStatisticsCard(api: widget.api)],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class StudentHome extends StatefulWidget {
  const StudentHome({
    super.key,
    required this.api,
    required this.user,
    required this.logout,
    this.pickProfilePhoto,
  });
  final Api api;
  final RowData user;
  final Future<void> Function() logout;
  final Future<String?> Function()? pickProfilePhoto;

  @override
  State<StudentHome> createState() => _StudentHomeState();
}

class _StudentHomeState extends State<StudentHome> {
  int tab = 0;
  String category = 'All';
  String query = '';
  String conditionFilter = 'All';
  double? minimumPrice;
  double? maximumPrice;
  final saved = <Object>{};
  final saving = <Object>{};
  bool loadingSaved = true;
  bool favorites = false;
  String? profilePhoto;
  late String profileName;
  late String profileEmail;
  bool profilePhotoBusy = false;
  int profilePhotoVersion = 0;
  late Future<List<RowData>> listings;
  late Future<List<RowData>> categoryData;
  late Future<List<RowData>> notifications;
  late Future<List<RowData>> chatCounts;
  late Future<List<RowData>> incomingFriendRequests;
  Timer? notificationTimer;
  Timer? messageTimer;
  Api get api => widget.api;

  Future<void> openFilters() async {
    List<RowData> loadedCategories;
    try {
      loadedCategories = await categoryData;
    } catch (_) {
      if (mounted)
        notice(
          context,
          'Could not load categories. Please refresh and try again.',
        );
      return;
    }
    double highest = 100;
    try {
      for (final row in await listings) {
        final price = double.tryParse('${row['price']}');
        if (price != null && price.isFinite && price > highest) highest = price;
      }
    } catch (_) {
      // Keep the filter accessible even while listings could not be loaded.
    }
    if (!mounted) return;
    if (minimumPrice != null && minimumPrice! > highest)
      highest = minimumPrice!;
    if (maximumPrice != null && maximumPrice! > highest)
      highest = maximumPrice!;
    final priceLimit = (highest / 10).ceilToDouble() * 10;
    final selected = await showModalBottomSheet<ListingFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ListingFilterSheet(
        priceLimit: priceLimit,
        categoryOptions: [
          for (final row in loadedCategories) value(row, 'name'),
        ],
        initial: ListingFilters(
          category: category,
          condition: conditionFilter,
          min: minimumPrice,
          max: maximumPrice,
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        category = selected.category;
        conditionFilter = selected.condition;
        minimumPrice = selected.min;
        maximumPrice = selected.max;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    profileName = value(widget.user, 'name');
    profileEmail = value(widget.user, 'email');
    listings = api.rows('/listings');
    categoryData = loadCategories();
    loadSaved();
    loadProfilePhoto();
    notifications = api.rows('/notifications');
    chatCounts = api.rows('/chats');
    incomingFriendRequests = api.rows('/friend-requests');
    messageTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && tab == 0)
        setState(() {
          chatCounts = api.rows('/chats');
          incomingFriendRequests = api.rows('/friend-requests');
        });
    });
    notificationTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && tab == 0) {
        setState(() {
          notifications = api.rows('/notifications');
        });
      }
    });
  }

  @override
  void dispose() {
    notificationTimer?.cancel();
    messageTimer?.cancel();
    super.dispose();
  }

  void refresh() => setState(() {
    listings = api.rows('/listings');
    categoryData = loadCategories();
    notifications = api.rows('/notifications');
    chatCounts = api.rows('/chats');
    incomingFriendRequests = api.rows('/friend-requests');
  });

  Future<List<RowData>> loadCategories() async {
    final rows = await api.rows('/categories');
    if (mounted &&
        category != 'All' &&
        !rows.any((row) => row['name'] == category)) {
      setState(() {
        category = 'All';
      });
    }
    return rows;
  }

  Future<void> open(Widget page, {bool update = false}) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted && update) refresh();
  }

  Future<void> loadProfilePhoto() async {
    final version = profilePhotoVersion;
    try {
      final data = await api.call('/profile/picture') as RowData;
      if (mounted && version == profilePhotoVersion) {
        setState(() {
          profilePhoto = value(data, 'image');
        });
      }
    } catch (_) {
      // The initials remain visible if the image is temporarily unavailable.
    }
  }

  Future<void> chooseProfilePhoto() async {
    if (profilePhotoBusy) return;
    try {
      String? image;
      if (widget.pickProfilePhoto != null) {
        image = await widget.pickProfilePhoto!();
      } else {
        final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 800,
          maxHeight: 800,
          imageQuality: 80,
        );
        if (picked == null) return;
        final bytes = await picked.readAsBytes();
        if (bytes.length < 12 || bytes.length > 2000000)
          throw const ApiException('Choose an image smaller than 2 MB.');
        final mime = switch (bytes) {
          [255, 216, ...] => 'jpeg',
          [137, 80, 78, 71, ...] => 'png',
          [82, 73, 70, 70, _, _, _, _, 87, 69, 66, 80, ...] => 'webp',
          _ => throw const ApiException('Choose a JPEG, PNG or WebP image.'),
        };
        image = 'data:image/$mime;base64,${base64Encode(bytes)}';
      }
      if (image == null || !mounted) return;
      profilePhotoVersion++;
      setState(() => profilePhotoBusy = true);
      await api.call('/profile/picture', method: 'PUT', data: {'image': image});
      if (mounted) {
        setState(() => profilePhoto = image);
        notice(context, 'Profile picture updated.');
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted && profilePhotoBusy) setState(() => profilePhotoBusy = false);
    }
  }

  Future<void> removeProfilePhoto() async {
    if (profilePhotoBusy ||
        !await confirm(
          context,
          'Remove profile picture?',
          'Your initials will be shown instead.',
        ))
      return;
    if (!mounted || profilePhotoBusy) return;
    profilePhotoVersion++;
    setState(() => profilePhotoBusy = true);
    try {
      await api.call('/profile/picture', method: 'DELETE');
      if (mounted) {
        setState(() => profilePhoto = null);
        notice(context, 'Profile picture removed.');
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => profilePhotoBusy = false);
    }
  }

  ImageProvider? profileImage() {
    final image = profilePhoto;
    if (image == null ||
        !image.startsWith('data:image/') ||
        !image.contains(','))
      return null;
    try {
      return MemoryImage(base64Decode(image.split(',').last));
    } on FormatException {
      return null;
    }
  }

  Future<void> loadSaved() async {
    try {
      final rows = await api.rows('/saved-listings');
      if (mounted) {
        setState(() {
          saved
            ..clear()
            ..addAll(rows.map((row) => row['id']).whereType<Object>());
          loadingSaved = false;
        });
      }
    } catch (ex) {
      if (mounted) {
        setState(() => loadingSaved = false);
        notice(context, 'Could not load saved products. Please try again.');
      }
    }
  }

  Future<bool> setSaved(RowData row, bool shouldSave) async {
    final id = row['id'] as Object;
    if (loadingSaved || saving.contains(id)) return false;
    setState(() => saving.add(id));
    try {
      await api.call(
        '/saved-listings/$id',
        method: shouldSave ? 'POST' : 'DELETE',
      );
      if (!mounted) return false;
      setState(() {
        if (shouldSave) {
          saved.add(id);
        } else {
          saved.remove(id);
        }
      });
      return true;
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
      return false;
    } finally {
      if (mounted) setState(() => saving.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: switch (tab) {
        1 => StudentRecordsPage(api: api, user: widget.user),
        2 => Exchange(api: api),
        3 => profile(),
        _ => marketplace(),
      },
    ),
    bottomNavigationBar: BottomTabs(
      index: tab,
      select: (value) {
        setState(() => tab = value);
        if (value == 0) refresh();
      },
      add: () => open(ListingEditor(api: api), update: true),
    ),
  );

  Widget marketplace() => Column(
    children: [
      Panel(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 19),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 150,
                      height: 35,
                      child: ClipRect(
                        child: OverflowBox(
                          maxWidth: 170,
                          maxHeight: 57,
                          child: Image.asset(
                            'assets/donut_logo.png',
                            width: 170,
                            height: 57,
                            fit: BoxFit.contain,
                            semanticLabel: 'Donut',
                          ),
                        ),
                      ),
                    ),
                    const Text(
                      'TAR UMT Campus',
                      style: TextStyle(
                        color: green,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                IconButton.filledTonal(
                  tooltip: 'Messages',
                  onPressed: () async {
                    await open(DonutInbox(api: api));
                    if (mounted)
                      setState(() {
                        chatCounts = api.rows('/chats');
                        incomingFriendRequests = api.rows('/friend-requests');
                      });
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: lavender,
                    foregroundColor: purple,
                  ),
                  icon: FutureBuilder<List<RowData>>(
                    future: chatCounts,
                    builder: (context, snapshot) {
                      final count = (snapshot.data ?? <RowData>[]).fold<int>(
                        0,
                        (sum, row) =>
                            sum + (int.tryParse('${row['unread'] ?? 0}') ?? 0),
                      );
                      return FutureBuilder<List<RowData>>(
                        future: incomingFriendRequests,
                        builder: (context, friendsSnapshot) {
                          final total =
                              count + (friendsSnapshot.data?.length ?? 0);
                          return Badge(
                            backgroundColor: Colors.red,
                            isLabelVisible: total > 0,
                            label: Text(total > 99 ? '99+' : '$total'),
                            child: const Icon(
                              Icons.chat_bubble_outline_rounded,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Notifications',
                  onPressed: () async {
                    await open(NotificationsPage(api: api, user: widget.user));
                    if (mounted) {
                      setState(() {
                        notifications = api.rows('/notifications');
                      });
                    }
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: lavender,
                    foregroundColor: purple,
                  ),
                  icon: FutureBuilder<List<RowData>>(
                    future: notifications,
                    builder: (context, snapshot) {
                      final count =
                          snapshot.data
                              ?.where((item) => item['is_read'] != true)
                              .length ??
                          0;
                      return Badge(
                        isLabelVisible: count > 0,
                        label: Text(count > 99 ? '99+' : '$count'),
                        child: const Icon(Icons.notifications_none_rounded),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextFormField(
              initialValue: query,
              onChanged: (text) => setState(() => query = text),
              decoration: InputDecoration(
                hintText: 'Search textbooks, gadgets…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Filters',
                      onPressed: openFilters,
                      icon: Badge(
                        isLabelVisible:
                            category != 'All' ||
                            conditionFilter != 'All' ||
                            minimumPrice != null ||
                            maximumPrice != null,
                        smallSize: 8,
                        child: const Icon(Icons.tune_rounded, color: purple),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Saved items',
                      onPressed: () => setState(() => favorites = !favorites),
                      icon: Icon(
                        favorites ? Icons.favorite : Icons.favorite_border,
                        color: purple,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<RowData>>(
              future: categoryData,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return TextButton.icon(
                    onPressed: () => setState(() {
                      categoryData = loadCategories();
                    }),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry categories'),
                  );
                }
                final names = [
                  for (final row in snapshot.data ?? <RowData>[])
                    value(row, 'name'),
                ];
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', ...names]
                        .map(
                          (label) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(label),
                              selected: category == label,
                              showCheckmark: false,
                              selectedColor: purple,
                              backgroundColor: field,
                              side: BorderSide.none,
                              shape: const StadiumBorder(),
                              labelStyle: TextStyle(
                                color: category == label ? Colors.white : ink,
                                fontWeight: FontWeight.w600,
                              ),
                              onSelected: (_) =>
                                  setState(() => category = label),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
      Expanded(
        child: AsyncBody(
          future: listings,
          onRetry: refresh,
          builder: (rows) {
            final needle = query.trim().toLowerCase();
            final matching = rows
                .where(
                  (row) =>
                      (!favorites || saved.contains(row['id'])) &&
                      (category == 'All' || row['category'] == category) &&
                      (conditionFilter == 'All' ||
                          row['condition_name'] == conditionFilter ||
                          (conditionFilter == 'Used: Good' &&
                              row['condition_name'] == 'Good') ||
                          (conditionFilter == 'Used: Fair' &&
                              row['condition_name'] == 'Fair')) &&
                      ((minimumPrice == null && maximumPrice == null) ||
                          (double.tryParse('${row['price']}') != null &&
                              (minimumPrice == null ||
                                  double.parse('${row['price']}') >=
                                      minimumPrice!) &&
                              (maximumPrice == null ||
                                  double.parse('${row['price']}') <=
                                      maximumPrice!))) &&
                      '${row['title']} ${row['category']}'
                          .toLowerCase()
                          .contains(needle),
                )
                .toList();
            return RefreshIndicator(
              onRefresh: () async {
                refresh();
                await listings;
              },
              child: matching.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Empty(
                          favorites
                              ? 'No saved items match your search.'
                              : 'No items found.',
                          icon: Icons.search,
                        ),
                      ],
                    )
                  : GridView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 21, 20, 16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 13,
                            mainAxisSpacing: 13,
                            mainAxisExtent: 225,
                          ),
                      itemCount: matching.length,
                      itemBuilder: (context, i) {
                        final row = matching[i];
                        void details() => open(
                          ItemDetails(
                            api: api,
                            item: row,
                            own: row['seller'] == widget.user['id'],
                            isSaved: saved.contains(row['id']),
                            onSaveChanged: (value) => setSaved(row, value),
                          ),
                          update: true,
                        );
                        return InkWell(
                          onTap: details,
                          borderRadius: BorderRadius.circular(25),
                          child: Panel(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      ItemPhoto(row, radius: 17),
                                      Positioned(
                                        top: 4,
                                        right: 4,
                                        child: IconButton.filled(
                                          visualDensity: VisualDensity.compact,
                                          style: IconButton.styleFrom(
                                            backgroundColor: Colors.white,
                                            foregroundColor: purple,
                                            overlayColor: Colors.transparent,
                                          ),
                                          tooltip: saved.contains(row['id'])
                                              ? 'Unsave item'
                                              : 'Save item',
                                          icon: Icon(
                                            saved.contains(row['id'])
                                                ? Icons.favorite
                                                : Icons.favorite_border,
                                            size: 17,
                                          ),
                                          onPressed:
                                              loadingSaved ||
                                                  saving.contains(row['id'])
                                              ? null
                                              : () => setSaved(
                                                  row,
                                                  !saved.contains(row['id']),
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  value(row, 'title'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  value(row, 'condition_name'),
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 12,
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Heading(
                                        rm(row['price']),
                                        size: 17,
                                      ),
                                    ),
                                    IconButton.filled(
                                      tooltip: 'View item',
                                      onPressed: details,
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.add, size: 17),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            );
          },
        ),
      ),
    ],
  );

  Widget profile() => ListView(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    children: [
      Panel(
        child: Column(
          children: [
            const SizedBox(height: 13),
            Stack(
              clipBehavior: Clip.none,
              children: [
                InkWell(
                  key: const ValueKey('profile-photo'),
                  onTap: profilePhotoBusy ? null : chooseProfilePhoto,
                  onLongPress:
                      profilePhotoBusy ||
                          profilePhoto == null ||
                          profilePhoto!.isEmpty
                      ? null
                      : removeProfilePhoto,
                  borderRadius: BorderRadius.circular(45),
                  child: CircleAvatar(
                    radius: 38,
                    backgroundColor: lavender,
                    backgroundImage: profileImage(),
                    child: profileImage() == null
                        ? Heading(
                            initials(profileName),
                            color: purple,
                            size: 28,
                          )
                        : null,
                  ),
                ),
                Positioned(
                  right: -3,
                  bottom: -3,
                  child: IgnorePointer(
                    child: CircleAvatar(
                      radius: 13,
                      backgroundColor: purple,
                      child: Icon(
                        Icons.camera_alt_outlined,
                        color: Colors.white,
                        size: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            Heading(profileName, size: 23),
            Text(profileEmail, style: const TextStyle(color: muted)),
            const SizedBox(height: 12),
            const Pill('✓ Verified Student', color: green),
            const SizedBox(height: 9),
          ],
        ),
      ),
      const SizedBox(height: 20),
      profileTile('Edit Profile', Icons.edit_outlined, purple, openEditProfile),
      profileTile(
        'My Listings',
        Icons.inventory_2_rounded,
        const Color(0xff4775e8),
        () => open(MyListings(api: api), update: true),
      ),
      profileTile('Liked Products', Icons.favorite_rounded, purple, () {
        setState(() {
          tab = 0;
          favorites = true;
          category = 'All';
          query = '';
          listings = api.rows('/listings');
        });
      }),
      profileTile(
        'Transaction History',
        Icons.history,
        const Color(0xffda732a),
        () => open(
          Scaffold(
            appBar: AppBar(title: const Text('Transaction History')),
            body: Records(api: api, user: widget.user, history: true),
          ),
        ),
      ),
      profileTile(
        'Contact Admin',
        Icons.support_agent,
        purple,
        () => open(ContactAdminPage(api: api, initialEmail: profileEmail)),
      ),
      FilledButton.tonal(
        onPressed: () async {
          try {
            await widget.logout();
          } catch (error) {
            if (mounted) notice(context, error.toString());
          }
        },
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xfffcf0f0),
          foregroundColor: Colors.red.shade600,
        ),
        child: const Text('Log Out'),
      ),
    ],
  );

  void openEditProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Edit Profile')),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              profileTile(
                'Change Username',
                Icons.edit_outlined,
                purple,
                () async {
                  final updated = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) => ChangeUsernamePage(
                        api: api,
                        currentName: profileName,
                      ),
                    ),
                  );
                  if (updated != null && mounted)
                    setState(() => profileName = updated);
                },
              ),
              profileTile(
                'Change Campus Email',
                Icons.alternate_email,
                purple,
                () async {
                  final updated = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) => ChangeCampusEmailPage(
                        api: api,
                        currentEmail: profileEmail,
                      ),
                    ),
                  );
                  if (updated != null && mounted)
                    setState(() => profileEmail = updated);
                },
              ),
              profileTile(
                'Change Password',
                Icons.lock_outline_rounded,
                purple,
                () => open(ChangePasswordPage(api: api)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget profileTile(
    String label,
    IconData icon,
    Color color,
    VoidCallback action,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 11),
    child: Panel(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 7),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: .10),
          child: Icon(icon, color: color, size: 21),
        ),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: const Icon(Icons.chevron_right, color: muted),
        onTap: action,
      ),
    ),
  );
}

class ChangeCampusEmailPage extends StatefulWidget {
  const ChangeCampusEmailPage({
    super.key,
    required this.api,
    required this.currentEmail,
  });
  final Api api;
  final String currentEmail;
  @override
  State<ChangeCampusEmailPage> createState() => _ChangeCampusEmailPageState();
}

class _ChangeCampusEmailPageState extends State<ChangeCampusEmailPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final code = TextEditingController();
  String? sentTo;
  String? error;
  bool busy = false;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> requestCode() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.send('/profile/email/request', {
        'email': email.text.trim(),
        'password': password.text,
      });
      if (mounted)
        setState(() {
          sentTo = value(result, 'email');
          code.clear();
        });
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> verify() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.send('/profile/email/verify', {
        'code': code.text.trim(),
      });
      if (mounted) Navigator.pop(context, value(result, 'email'));
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change Campus Email')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Current email: ${widget.currentEmail}'),
        const SizedBox(height: 16),
        TextField(
          controller: email,
          readOnly: sentTo != null,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          textCapitalization: TextCapitalization.none,
          decoration: const InputDecoration(labelText: 'New campus email'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: password,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Current password'),
        ),
        if (sentTo != null) ...[
          const SizedBox(height: 16),
          Text('Enter the verification code sent to $sentTo.'),
          const SizedBox(height: 12),
          TextField(
            controller: code,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: const InputDecoration(labelText: 'Verification code'),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error!, style: const TextStyle(color: Colors.red)),
        ],
        const SizedBox(height: 18),
        PrimaryButton(
          sentTo == null ? 'Send Verification Code' : 'Verify and Change Email',
          busy
              ? null
              : sentTo == null
              ? requestCode
              : verify,
        ),
        if (sentTo != null) ...[
          TextButton(
            onPressed: busy ? null : requestCode,
            child: const Text('Resend code'),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => setState(() {
                    sentTo = null;
                    error = null;
                  }),
            child: const Text('Use a different email'),
          ),
        ],
      ],
    ),
  );
}

class ChangeUsernamePage extends StatefulWidget {
  const ChangeUsernamePage({
    super.key,
    required this.api,
    required this.currentName,
  });
  final Api api;
  final String currentName;
  @override
  State<ChangeUsernamePage> createState() => _ChangeUsernamePageState();
}

class _ChangeUsernamePageState extends State<ChangeUsernamePage> {
  late final name = TextEditingController(text: widget.currentName);
  bool busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final next = name.text.trim();
    if (next.isEmpty) {
      setState(() => error = 'Enter a username.');
      return;
    }
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.call(
        '/profile/name',
        method: 'PUT',
        data: {'name': next},
      ) as RowData;
      if (mounted) Navigator.pop(context, value(result, 'name'));
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change Username')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Your username is visible to other users.'),
        const SizedBox(height: 16),
        TextField(
          controller: name,
          maxLength: 100,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: 'Username', errorText: error),
        ),
        const SizedBox(height: 16),
        PrimaryButton('Save', busy ? null : save),
      ],
    ),
  );
}

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key, required this.api, this.admin = false});
  final Api api;
  final bool admin;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final current = TextEditingController();
  final next = TextEditingController();
  final confirmation = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    current.dispose();
    next.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    final minimum = widget.admin ? 12 : 8;
    if (next.text.length < minimum) {
      setState(
        () => error = 'Use at least $minimum characters for your new password.',
      );
      return;
    }
    if (next.text != confirmation.text) {
      setState(() => error = 'New passwords do not match.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.send('/change-password', {
        'currentPassword': current.text,
        'newPassword': next.text,
      });
      if (mounted) {
        Navigator.pop(context);
        notice(context, 'Password changed successfully.');
      }
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Change Password')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Current Password'),
              input(current, 'Enter current password', secret: true),
              const SizedBox(height: 16),
              const FieldLabel('New Password'),
              input(
                next,
                'At least ${widget.admin ? 12 : 8} characters',
                secret: true,
              ),
              const SizedBox(height: 16),
              const FieldLabel('Confirm New Password'),
              input(confirmation, 'Re-enter new password', secret: true),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 24),
              PrimaryButton('Save Password', busy ? null : save),
            ],
          ),
        ),
      ],
    ),
  );
}

class Records extends StatefulWidget {
  const Records({
    super.key,
    required this.api,
    this.user,
    this.history = false,
    this.admin = false,
    this.showHeader = true,
  });
  final Api api;
  final RowData? user;
  final bool history;
  final bool admin;
  final bool showHeader;
  @override
  State<Records> createState() => _RecordsState();
}

class _RecordsState extends State<Records> {
  late Future<List<RowData>> data;
  String query = '';
  String filter = 'All';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    data = load();
  }

  Future<List<RowData>> load() =>
      widget.api.rows('/requests?admin=${widget.admin}');
  void refresh() => setState(() {
    data = load();
  });

  Future<void> change(RowData row, String status) async {
    if (busy) return;
    final (title, message) = switch (status) {
      'Approved' => (
        'Approve this request?',
        'The buyer will be notified. Other pending requests for this item may be rejected.',
      ),
      'Rejected' => (
        'Reject this request?',
        'The buyer will be notified that you declined the request.',
      ),
      'Completed' => (
        'Mark as completed?',
        'Confirm that the transaction has been completed.',
      ),
      _ => ('Confirm change?', 'Change the status of this request?'),
    };
    if (!await confirm(context, title, message) || !mounted || busy) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/requests/${row['id']}', {'status': status});
      if (mounted) refresh();
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> cancelRequest(RowData row) async {
    if (busy) return;
    if (!await confirm(
      context,
      'Cancel this request?',
      'Your purchase request will be cancelled and the seller will be notified.',
    ))
      return;
    if (!mounted || busy) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/requests/${row['id']}/cancel');
      if (mounted) {
        notice(context, 'Purchase request cancelled.');
        refresh();
      }
    } catch (ex) {
      if (mounted) {
        notice(context, ex.toString());
        refresh();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> adminStopTransaction(RowData row) async {
    if (busy) return;
    final decision = await showDialog<RowData>(
      context: context,
      builder: (_) =>
          _StopTransactionDialog(approved: row['status'] == 'Approved'),
    );
    if (decision == null) return;
    if (!mounted || busy) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/admin/requests/${row['id']}/cancel', {
        ...decision,
      });
      if (mounted) {
        notice(context, 'Transaction cancelled.');
        refresh();
      }
    } catch (ex) {
      if (mounted) {
        notice(context, ex.toString());
        refresh();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void viewAdminTransaction(RowData row) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Transaction details'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('ID: ${value(row, 'id')}'),
              Text('Item: ${value(row, 'title')}'),
              Text('Buyer: ${value(row, 'buyer_name')}'),
              Text('Seller: ${value(row, 'seller_name')}'),
              Text('Price: ${rm(row['price'], fixed: true)}'),
              Text('Payment method: ${value(row, 'payment')}'),
              Text('Meetup location: ${value(row, 'meetup')}'),
              Text('Status: ${value(row, 'status')}'),
              Text('Request date: ${adminDate(row['created_at'])}'),
              if (value(row, 'stop_reason').isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Stopped by: ${value(row, 'stopped_by_name').isEmpty ? 'Administrator' : value(row, 'stopped_by_name')}',
                ),
                Text('Stopped at: ${adminDate(row['stopped_at'])}'),
                Text('Reason: ${value(row, 'stop_reason')}'),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  Future<void> proposeTime(RowData row) async {
    final selected = await chooseMeetup(
      context,
      parseMeetupTime(row['meetup_at']),
    );
    if (selected == null || !mounted || busy) return;
    if (!await confirm(
          context,
          'Propose this time?',
          'Send ${formatMeetup(selected)} to the buyer for confirmation?',
        ) ||
        !mounted ||
        busy) {
      return;
    }
    setState(() => busy = true);
    try {
      await widget.api.send('/requests/${row['id']}/propose-time', {
        'meetupAt': selected.toUtc().toIso8601String(),
      });
      if (mounted) {
        notice(context, 'New time proposed to the buyer.');
        refresh();
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> declineTime(RowData row) async {
    if (busy) return;
    if (!await confirm(
      context,
      'Decline proposed time?',
      'This will close the purchase request.',
    )) {
      return;
    }
    if (!mounted || busy) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/requests/${row['id']}/decline-time');
      if (mounted) {
        notice(context, 'Proposed time declined.');
        refresh();
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> acceptTime(RowData row) async {
    if (busy) return;
    if (!await confirm(
      context,
      'Confirm meetup time?',
      'Accept the seller’s proposed meetup time?',
    )) {
      return;
    }
    if (!mounted || busy) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/requests/${row['id']}/accept-time');
      if (mounted) {
        notice(context, 'Meetup time confirmed.');
        refresh();
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => widget.admin
      ? desktop()
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.history && widget.showHeader)
              sectionHeader(
                widget.admin ? 'Transaction Monitoring' : 'Purchase Requests',
                Icons.receipt_long,
                widget.admin ? adminBlue : purple,
                refresh,
              ),
            if (widget.admin)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 13, 20, 0),
                child: TextField(
                  decoration: const InputDecoration(
                    fillColor: Colors.white,
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search item, buyer or seller',
                  ),
                  onChanged: (text) =>
                      setState(() => query = text.trim().toLowerCase()),
                ),
              ),
            if (!widget.history)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 2),
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(40),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final item in ['All', 'Buying', 'Selling'])
                              Semantics(
                                button: true,
                                selected: item == filter,
                                child: InkWell(
                                  key: ValueKey('records-filter-$item'),
                                  onTap: () => setState(() => filter = item),
                                  borderRadius: BorderRadius.circular(36),
                                  overlayColor: const WidgetStatePropertyAll(
                                    Colors.transparent,
                                  ),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: item == filter
                                          ? lavender
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(36),
                                    ),
                                    child: Text(
                                      item,
                                      style: TextStyle(
                                        color: item == filter ? purple : muted,
                                        fontWeight: item == filter
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: AsyncBody(
                future: data,
                onRetry: refresh,
                builder: (rows) {
                  final visible = rows.where((row) {
                    final status = row['status'];
                    final searchable =
                        "${row['id']} ${row['title']} ${row['buyer_name']} ${row['seller_name']}"
                            .toLowerCase();
                    if (widget.admin && !searchable.contains(query)) {
                      return false;
                    }
                    if (widget.history &&
                        status != 'Completed' &&
                        status != 'Rejected' &&
                        status != 'Cancelled') {
                      return false;
                    }
                    if (filter == 'All') return true;
                    if (widget.admin) return status == filter;
                    final party = filter == 'Selling' ? 'seller' : 'buyer';
                    return row[party] == widget.user?['id'];
                  }).toList();
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (visible.isEmpty)
                        const Empty('No transactions to show.'),
                      for (final row in visible)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Panel(child: record(row)),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        );

  Widget desktop() => Padding(
    padding: const EdgeInsets.fromLTRB(32, 32, 32, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        adminPageHeader('Transaction Monitoring', refresh),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.start,
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              adminSearch(
                'Search ID, item, buyer or seller',
                (text) => setState(() => query = text.trim().toLowerCase()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<RowData>>(
          future: data,
          builder: (context, snapshot) {
            final matching =
                snapshot.connectionState == ConnectionState.done &&
                    !snapshot.hasError
                ? snapshot.data
                      ?.where(
                        (row) =>
                            "${row['id']} ${row['title']} ${row['buyer_name']} ${row['seller_name']}"
                                .toLowerCase()
                                .contains(query),
                      )
                      .toList()
                : null;
            return SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.start,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mode in [
                    'All',
                    'Pending',
                    'Approved',
                    'Rejected',
                    'Completed',
                    'Cancelled',
                  ])
                    ChoiceChip(
                      label: Text(
                        matching == null
                            ? mode
                            : '$mode (${mode == 'All' ? matching.length : matching.where((row) => row['status'] == mode).length})',
                      ),
                      selected: filter == mode,
                      onSelected: (_) => setState(() => filter = mode),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 24),
        Expanded(
          child: AsyncBody(
            future: data,
            onRetry: refresh,
            builder: (rows) {
              final visible = rows.where((row) {
                final text =
                    "${row['id']} ${row['title']} ${row['buyer_name']} ${row['seller_name']}"
                        .toLowerCase();
                return text.contains(query) &&
                    (filter == 'All' || row['status'] == filter);
              }).toList();
              return AdminTable(
                minWidth: 1700,
                columns: const [
                  'ID',
                  'PHOTO',
                  'ITEM',
                  'BUYER',
                  'SELLER',
                  'PRICE',
                  'PAYMENT METHOD',
                  'MEETUP LOCATION',
                  'STATUS',
                  'REQUEST DATE',
                  'ACTIONS',
                ],
                sortKeys: [
                  for (final row in visible)
                    [
                      row['id'],
                      null,
                      row['title'],
                      row['buyer_name'],
                      row['seller_name'],
                      num.tryParse('${row['price']}'),
                      row['payment'],
                      row['meetup'],
                      row['status'],
                      row['created_at'],
                      null,
                    ],
                ],
                rows: [
                  for (final row in visible)
                    DataRow(
                      cells: [
                        DataCell(adminCell(value(row, 'id'))),
                        DataCell(
                          SizedBox.square(
                            dimension: 38,
                            child: ItemPhoto(
                              row,
                              radius: 6,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        DataCell(adminCell(value(row, 'title'))),
                        DataCell(adminCell(value(row, 'buyer_name'))),
                        DataCell(adminCell(value(row, 'seller_name'))),
                        DataCell(adminCell(rm(row['price'], fixed: true))),
                        DataCell(
                          adminCell(
                            value(row, 'payment').isEmpty
                                ? '—'
                                : value(row, 'payment'),
                          ),
                        ),
                        DataCell(
                          adminCell(
                            value(row, 'meetup').isEmpty
                                ? '—'
                                : value(row, 'meetup'),
                          ),
                        ),
                        DataCell(Pill(value(row, 'status'), color: adminBlue)),
                        DataCell(
                          Text(
                            value(
                              row,
                              'created_at',
                            ).split(RegExp('[T ]')).first,
                          ),
                        ),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              adminAction(
                                'View transaction',
                                Icons.visibility_outlined,
                                () => viewAdminTransaction(row),
                              ),
                              if (row['status'] == 'Pending' ||
                                  row['status'] == 'Approved')
                                adminAction(
                                  'Stop transaction',
                                  Icons.block_outlined,
                                  busy ? null : () => adminStopTransaction(row),
                                  danger: true,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );

  Widget record(RowData row) {
    final status = value(row, 'status');
    final seller = row['seller'] == widget.user?['id'];
    final meetupTime = parseMeetupTime(row['meetup_at']);
    void openDetails() => Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            PurchaseRequestDetails(api: widget.api, row: row, isSeller: seller),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: openDetails,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox.square(
                dimension: 72,
                child: ItemPhoto(row, radius: 12, fit: BoxFit.contain),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Heading(value(row, 'title')),
                    const SizedBox(height: 8),
                    Text('Total: ${rm(row['price'], fixed: true)}'),
                    const SizedBox(height: 4),
                    Text(
                      'Meetup location: ${value(row, 'meetup').isEmpty ? 'Not provided' : value(row, 'meetup')}',
                      style: const TextStyle(color: muted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Meetup time: ${meetupTime == null ? 'Not provided' : formatMeetup(meetupTime)}',
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Material(
          color: lavender,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: ValueKey('request-status-${row['id']}'),
            onTap: openDetails,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      status,
                      style: const TextStyle(
                        color: purple,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: purple),
                ],
              ),
            ),
          ),
        ),
        if (status == 'Pending' &&
            row['meetup_proposed_by'] == row['seller'] &&
            row['meetup_at'] != null)
          const Text(
            'Awaiting buyer confirmation',
            style: TextStyle(color: purple),
          ),
        if (widget.admin)
          Wrap(
            spacing: 6,
            children: [
              if (status == 'Pending' || status == 'Approved')
                TextButton.icon(
                  onPressed: busy ? null : () => adminStopTransaction(row),
                  icon: const Icon(Icons.block_outlined),
                  label: const Text('Stop'),
                ),
            ],
          ),
        if (!widget.admin &&
            !seller &&
            status == 'Pending' &&
            row['meetup_proposed_by'] == row['seller'] &&
            row['meetup_at'] != null)
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: busy ? null : () => acceptTime(row),
                style: TextButton.styleFrom(
                  backgroundColor: lavender,
                  foregroundColor: purple,
                ),
                child: const Text('Accept Proposed Time'),
              ),
              TextButton(
                onPressed: busy ? null : () => declineTime(row),
                child: const Text('Decline'),
              ),
            ],
          ),
        if (!widget.admin &&
            !seller &&
            row['buyer'] == widget.user?['id'] &&
            status == 'Pending')
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: busy ? null : () => cancelRequest(row),
              icon: const Icon(Icons.close_rounded),
              label: const Text('Cancel Request'),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
            ),
          ),
        if (!widget.admin && seller && status == 'Pending')
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (row['meetup_proposed_by'] != row['seller'] ||
                    row['meetup_at'] == null) ...[
                  FilledButton.icon(
                    onPressed: busy ? null : () => change(row, 'Approved'),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Approve'),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  onPressed: busy ? null : () => proposeTime(row),
                  icon: const Icon(Icons.schedule_rounded),
                  label: const Text('Propose another time'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: purple,
                    overlayColor: Colors.transparent,
                    side: const BorderSide(color: purple),
                    minimumSize: const Size(0, 48),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: busy ? null : () => change(row, 'Rejected'),
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Reject'),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                ),
              ],
            ),
          ),
        if (!widget.admin && seller && status == 'Approved')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: busy ? null : () => change(row, 'Completed'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xff49b882),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 44),
                ),
                icon: const Icon(Icons.check_rounded, size: 20),
                label: const Text('Mark Completed'),
              ),
            ),
          ),
      ],
    );
  }
}

class PurchaseRequestDetails extends StatelessWidget {
  const PurchaseRequestDetails({
    super.key,
    required this.api,
    required this.row,
    required this.isSeller,
  });
  final Api api;
  final RowData row;
  final bool isSeller;

  @override
  Widget build(BuildContext context) {
    final status = value(row, 'status');
    final done = status == 'Completed';
    final approved = status == 'Approved' || done;
    final stopped = status == 'Rejected' || status == 'Cancelled';
    final meetupTime = parseMeetupTime(row['meetup_at']);
    final created = value(row, 'created_at').replaceFirst('T', ' ');
    final completed = value(row, 'completed_at').replaceFirst('T', ' ');
    final approvedAt = value(row, 'approved_at').replaceFirst('T', ' ');
    final rejectedAt = value(row, 'rejected_at').replaceFirst('T', ' ');
    return Scaffold(
      appBar: AppBar(title: const Text('Request Details')),
      body: ListView(
        key: const ValueKey('purchase-request-details-list'),
        padding: const EdgeInsets.all(20),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'REQUEST NUMBER',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '#${value(row, 'id')}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (created.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            const Text(
                              'PLACED',
                              style: TextStyle(
                                color: muted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(created),
                          ],
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'TOTAL',
                          style: TextStyle(
                            color: muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          rm(row['price'], fixed: true),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 10),
                const Heading('Request tracking', size: 19),
                const SizedBox(height: 6),
                Text(
                  'Current status: $status',
                  style: const TextStyle(color: muted),
                ),
                const SizedBox(height: 16),
                _RequestTrackingStep(
                  label: 'Request placed',
                  detail: created,
                  complete: true,
                  last: false,
                ),
                if (!stopped) ...[
                  _RequestTrackingStep(
                    label: 'Approved',
                    detail: approved ? approvedAt : '',
                    complete: approved,
                    last: false,
                  ),
                  _RequestTrackingStep(
                    label: 'Completed',
                    detail: done ? completed : '',
                    complete: done,
                    last: true,
                  ),
                ] else
                  _RequestTrackingStep(
                    label: status,
                    detail: status == 'Rejected'
                        ? rejectedAt
                        : value(row, 'stopped_at').replaceFirst('T', ' '),
                    complete: true,
                    last: true,
                    stopped: true,
                  ),
                if (status == 'Cancelled' &&
                    value(row, 'stop_reason').isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Stopped by: ${value(row, 'stopped_by_name').isEmpty ? 'Administrator' : 'Administrator ${value(row, 'stopped_by_name')}'}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text('Reason: ${value(row, 'stop_reason')}'),
                  if (value(row, 'stopped_at').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Stopped at: ${value(row, 'stopped_at').replaceFirst('T', ' ')}',
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ],
                if (status == 'Cancelled' &&
                    value(row, 'stop_reason').isEmpty &&
                    value(row, 'stopped_at').isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text('Cancelled by: Buyer'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox.square(
                      dimension: 84,
                      child: ItemPhoto(row, radius: 12, fit: BoxFit.contain),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Heading(value(row, 'title'), size: 19),
                          const SizedBox(height: 8),
                          Text(
                            rm(row['price'], fixed: true),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Heading('Meetup details', size: 18),
                const SizedBox(height: 10),
                Text(
                  'Location: ${value(row, 'meetup').isEmpty ? 'Not provided' : value(row, 'meetup')}',
                ),
                const SizedBox(height: 5),
                Text(
                  'Time: ${meetupTime == null ? 'Not provided' : formatMeetup(meetupTime)}',
                ),
                const SizedBox(height: 5),
                Text(
                  '${done ? 'Paid by' : 'Payment method'}: ${value(row, 'payment').isEmpty ? 'Not provided' : value(row, 'payment')}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: lavender,
                      child: Icon(Icons.person_outline, color: purple),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSeller ? 'Buyer' : 'Seller',
                            style: const TextStyle(color: muted),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            value(row, isSeller ? 'buyer_name' : 'seller_name'),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: purple,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => openDonutChat(
                    context,
                    api,
                    '/chats/request/${row['id']}',
                  ),
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: Text(isSeller ? 'Contact Buyer' : 'Contact Seller'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestTrackingStep extends StatelessWidget {
  const _RequestTrackingStep({
    required this.label,
    required this.complete,
    required this.last,
    this.detail = '',
    this.stopped = false,
  });
  final String label;
  final String detail;
  final bool complete;
  final bool last;
  final bool stopped;

  @override
  Widget build(BuildContext context) {
    final color = complete
        ? (stopped ? Colors.red : purple)
        : const Color(0xffc8cbd4);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Icon(
                  complete
                      ? (stopped
                            ? Icons.cancel_rounded
                            : Icons.check_circle_rounded)
                      : Icons.radio_button_unchecked,
                  color: color,
                  size: 23,
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: color.withValues(alpha: .45),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: complete ? ink : muted,
                    ),
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      style: const TextStyle(color: muted, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StopTransactionDialog extends StatefulWidget {
  const _StopTransactionDialog({required this.approved});
  final bool approved;
  @override
  State<_StopTransactionDialog> createState() => _StopTransactionDialogState();
}

class _StopTransactionDialogState extends State<_StopTransactionDialog> {
  final reason = TextEditingController();
  String? error;
  bool relist = false;
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Stop transaction?'),
    content: SizedBox(
      width: 400,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The buyer and seller will be notified of the reason. The transaction history will be kept.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reason,
              maxLength: 200,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Reason for stopping',
                hintText: 'Explain why this transaction is being stopped',
              ),
            ),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
            SuggestedReasons(
              controller: reason,
              options: const [
                'Suspected fraud',
                'Prohibited item',
                'Reported policy violation',
                'Safety concern',
              ],
            ),
            const SizedBox(height: 10),
            if (widget.approved)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: relist,
                onChanged: (value) => setState(() => relist = value ?? false),
                title: const Text('Make the item available again'),
                subtitle: const Text(
                  'If unchecked, the item will be removed until an administrator restores it.',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              )
            else
              const Text(
                'The listing remains available. To remove it, stop all active requests first.',
                style: TextStyle(color: muted),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          final text = reason.text.trim();
          if (text.isEmpty) {
            setState(() {
              error = 'Enter a reason for stopping this transaction.';
            });
            return;
          }
          Navigator.pop(context, {
            'reason': text,
            if (widget.approved) 'relist': relist,
          });
        },
        child: const Text('Stop Transaction'),
      ),
    ],
  );
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.api, required this.user});
  final Api api;
  final RowData user;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late Future<List<RowData>> data;
  @override
  void initState() {
    super.initState();
    data = widget.api.rows('/notifications');
  }

  void refresh() => setState(() {
    data = widget.api.rows('/notifications');
  });

  Future<void> openNotification(RowData notification) async {
    try {
      if (notification['is_read'] != true) {
        await widget.api.send('/notifications/${notification['id']}/read');
      }
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => notification['listing_action_id'] != null
              ? ListingModerationNotificationPage(notification: notification)
              : notification['exchange_action_id'] != null
              ? ExchangeModerationNotificationPage(
                  api: widget.api,
                  notification: notification,
                )
              : notification['report_id'] != null
              ? ReportNotificationPage(notification: notification)
              : Scaffold(
                  appBar: AppBar(
                    title: Text(
                      notification['request_id'] == null
                          ? 'Blind Donut Exchange'
                          : 'Purchase Requests',
                    ),
                  ),
                  body: notification['request_id'] == null
                      ? Exchange(api: widget.api)
                      : Records(api: widget.api, user: widget.user),
                ),
        ),
      );
      if (mounted) refresh();
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: AsyncBody(
      future: data,
      onRetry: refresh,
      builder: (rows) => RefreshIndicator(
        onRefresh: () async {
          refresh();
          await data;
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (rows.isEmpty)
              const Empty(
                'No notifications yet.',
                icon: Icons.notifications_none,
              ),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: lavender,
                      child: Icon(
                        row['is_read'] == true
                            ? Icons.notifications_none
                            : Icons.notifications_active,
                        color: purple,
                      ),
                    ),
                    title: Text(
                      value(row, 'message'),
                      style: TextStyle(
                        fontWeight: row['is_read'] == true
                            ? FontWeight.normal
                            : FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      [
                        if (value(row, 'listing_title').isNotEmpty)
                          value(row, 'listing_title'),
                        value(row, 'created_at').replaceFirst('T', ' '),
                      ].join(' · '),
                    ),
                    onTap: () => openNotification(row),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class ExchangeModerationNotificationPage extends StatefulWidget {
  const ExchangeModerationNotificationPage({
    super.key,
    required this.api,
    required this.notification,
  });
  final Api api;
  final RowData notification;
  @override
  State<ExchangeModerationNotificationPage> createState() =>
      _ExchangeModerationNotificationPageState();
}

class _ExchangeModerationNotificationPageState
    extends State<ExchangeModerationNotificationPage> {
  late Future<RowData> detail;
  @override
  void initState() {
    super.initState();
    detail = load();
  }

  Future<RowData> load() => widget.api
      .call('/notifications/${widget.notification['id']}/exchange')
      .then((v) => v as RowData);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Exchange Update')),
    body: AsyncBody<RowData>(
      future: detail,
      onRetry: () => setState(() {
        detail = load();
      }),
      builder: (row) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: ItemPhoto(row, fit: BoxFit.contain),
                ),
                const SizedBox(height: 14),
                Heading(value(row, 'title'), size: 21),
                const SizedBox(height: 8),
                Text('Exchange item ID: ${value(row, 'id')}'),
                const SizedBox(height: 12),
                Text('Action: ${value(row, 'action')}'),
                const SizedBox(height: 8),
                const Text(
                  'Reason',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(value(row, 'reason')),
                const SizedBox(height: 8),
                Text(
                  'Administrator: ${value(row, 'administrator_name').isEmpty ? 'Administrator' : value(row, 'administrator_name')}',
                ),
                Text(
                  value(row, 'created_at').replaceFirst('T', ' '),
                  style: const TextStyle(color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            'Open Exchange',
            () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Blind Donut Exchange')),
                  body: Exchange(api: widget.api),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class ReportNotificationPage extends StatelessWidget {
  const ReportNotificationPage({super.key, required this.notification});
  final RowData notification;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Report Update')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Heading(value(notification, 'report_title'), size: 21),
              const SizedBox(height: 12),
              Text('Status: ${value(notification, 'report_status')}'),
              const SizedBox(height: 8),
              const Text(
                'Your report',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(value(notification, 'report_reason')),
              if (value(notification, 'report_review_note').isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text(
                  'Administrator note',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(value(notification, 'report_review_note')),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class ListingModerationNotificationPage extends StatelessWidget {
  const ListingModerationNotificationPage({
    super.key,
    required this.notification,
  });
  final RowData notification;
  @override
  Widget build(BuildContext context) {
    final moderator = value(notification, 'moderator_name').trim();
    return Scaffold(
      appBar: AppBar(title: const Text('Listing Update')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Heading(value(notification, 'listing_title'), size: 21),
                const SizedBox(height: 6),
                Text(
                  'Listing ID: ${value(notification, 'listing_id')}',
                  style: const TextStyle(color: muted),
                ),
                const SizedBox(height: 20),
                const Text('Action', style: TextStyle(color: muted)),
                const SizedBox(height: 4),
                Text(
                  value(notification, 'listing_action'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                const Text('Reason', style: TextStyle(color: muted)),
                const SizedBox(height: 4),
                Text(value(notification, 'listing_reason')),
                const SizedBox(height: 14),
                const Text('By', style: TextStyle(color: muted)),
                const SizedBox(height: 4),
                Text(
                  moderator.isEmpty
                      ? 'Administrator'
                      : 'Administrator $moderator',
                ),
                const SizedBox(height: 14),
                const Text('Date', style: TextStyle(color: muted)),
                const SizedBox(height: 4),
                Text(value(notification, 'created_at').replaceFirst('T', ' ')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Exchange extends StatefulWidget {
  const Exchange({super.key, required this.api, this.pickPhoto});
  final Api api;
  final Future<String?> Function()? pickPhoto;
  @override
  State<Exchange> createState() => _ExchangeState();
}

class _ExchangeState extends State<Exchange> {
  late Future<RowData> data;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    data = load();
  }

  Future<RowData> load() async => await widget.api.call('/exchange') as RowData;
  void refresh() => setState(() {
    data = load();
  });

  Future<void> respondToMatch(RowData match, String decision) async {
    if (busy) return;
    final ok = await confirm(
      context,
      decision == 'Accept' ? 'Accept this exchange?' : 'Reject this exchange?',
      decision == 'Accept'
          ? 'The exchange will be confirmed when both users accept.'
          : 'Both users will be notified. Each can choose to join the queue again.',
    );
    if (!ok || !mounted || busy) return;
    setState(() => busy = true);
    try {
      final result = await widget.api.send(
        '/exchange/matches/${match['match_id']}/decision',
        {'decision': decision},
      );
      if (mounted) {
        notice(
          context,
          result['status'] == 'Confirmed'
              ? 'Exchange confirmed.'
              : decision == 'Reject'
              ? 'Exchange declined.'
              : 'Waiting for the other user.',
        );
        refresh();
      }
    } catch (ex) {
      if (mounted) {
        notice(context, ex.toString());
        refresh();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> removeContribution(RowData item) async {
    if (busy) return;
    final confirmed = await confirm(
      context,
      'Remove this item?',
      'Remove ${value(item, 'title')} from the exchange pool? If it is waiting for a match, the search will stop.',
    );
    if (!confirmed || !mounted || busy) return;
    setState(() => busy = true);
    try {
      await widget.api.call('/exchange/${item['id']}', method: 'DELETE');
      if (mounted) {
        notice(context, 'Item removed from the exchange pool.');
        refresh();
      }
    } catch (ex) {
      if (mounted) {
        notice(context, ex.toString());
        refresh();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> markFinished(RowData match) async {
    if (busy) return;
    final confirmed = await confirm(
      context,
      'Mark exchange as finished?',
      'Let the other student know you consider this exchange finished. It will be finished when both students have marked it.',
    );
    if (!confirmed || !mounted || busy) return;
    setState(() => busy = true);
    try {
      final result = await widget.api.send(
        '/exchange/matches/${match['match_id']}/finish',
      );
      if (mounted) {
        notice(
          context,
          result['status'] == 'Finished'
              ? 'Exchange finished.'
              : 'Waiting for the other user to finish.',
        );
        refresh();
      }
    } catch (ex) {
      if (mounted) {
        notice(context, ex.toString());
        refresh();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> match(RowData item) async {
    if (busy) return;
    final confirmed = await confirm(
      context,
      'Exchange this item?',
      'Use ${value(item, 'title')} for a random exchange? Each contribution can be exchanged once.',
    );
    if (!confirmed || !mounted || busy) return;
    setState(() => busy = true);
    try {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ExchangeReveal(
            api: widget.api,
            contributionId: item['id'] as int,
          ),
        ),
      );
      if (mounted) refresh();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      sectionHeader(
        'Blind Donut Exchange',
        Icons.card_giftcard,
        purple,
        refresh,
      ),
      Expanded(
        child: AsyncBody(
          future: data,
          onRetry: refresh,
          builder: (result) {
            final contributions = toRows(result['contributions']);
            final matches = toRows(result['matches']);
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Panel(
                  color: lavender,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.card_giftcard_rounded,
                        size: 45,
                        color: purple,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Contribute an item and discover a surprise from others.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted),
                      ),
                      const SizedBox(height: 14),
                      PrimaryButton('Contribute Item', () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => Contribution(
                              api: widget.api,
                              pickPhoto: widget.pickPhoto,
                            ),
                          ),
                        );
                        if (mounted) refresh();
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const Heading('Swap Gifts'),
                const SizedBox(height: 10),
                if (contributions.isEmpty && matches.isEmpty)
                  const Empty('No contributions yet.'),
                for (final item in contributions) ...[
                  Builder(
                    builder: (context) {
                      final linked = matches
                          .where(
                            (m) =>
                                m['contribution'] != null &&
                                m['contribution'].toString() ==
                                    item['id'].toString(),
                          )
                          .toList();
                      final exchanged =
                          item['has_exchanged'] == true ||
                          item['has_exchanged'] == 1;
                      return Panel(
                        padding: const EdgeInsets.all(12),
                        child: linked.isNotEmpty
                            ? Column(
                                children: [
                                  if (linked.first['match_status'] ==
                                      'Pending') ...[
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Pill(
                                        linked.first['my_decision'] ==
                                                'Accepted'
                                            ? 'Waiting for other user'
                                            : 'Awaiting confirmation',
                                        color: purple,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ] else if (linked.first['cancelled'] ==
                                          true ||
                                      linked.first['cancelled'] == 1) ...[
                                    const Align(
                                      alignment: Alignment.centerLeft,
                                      child: Pill(
                                        'Cancelled by admin',
                                        color: Colors.red,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ] else if (linked.first['match_status'] ==
                                      'Confirmed') ...[
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Pill(
                                        exchangeFlag(
                                              linked.first['my_finished'],
                                            )
                                            ? 'Waiting for other user to finish'
                                            : 'Confirmed',
                                        color: green,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                  ] else if (linked.first['match_status'] ==
                                      'Finished') ...[
                                    const Align(
                                      alignment: Alignment.centerLeft,
                                      child: Pill('Finished', color: green),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  _SwapMatchedCard(
                                    given: item,
                                    received: linked.first,
                                  ),
                                  if (value(
                                    linked.first,
                                    'description',
                                  ).isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          value(linked.first, 'description'),
                                          style: const TextStyle(color: ink),
                                        ),
                                      ),
                                    ),
                                  if (linked.first['match_status'] ==
                                      'Pending') ...[
                                    if (linked.first['my_decision'] ==
                                        'Pending')
                                      Padding(
                                        padding: const EdgeInsets.only(top: 10),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: SizedBox(
                                                height: 48,
                                                child: OutlinedButton(
                                                  onPressed: busy
                                                      ? null
                                                      : () => respondToMatch(
                                                          linked.first,
                                                          'Accept',
                                                        ),
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                        foregroundColor: purple,
                                                        overlayColor:
                                                            Colors.transparent,
                                                        side: const BorderSide(
                                                          color: purple,
                                                          width: 1,
                                                        ),
                                                      ),
                                                  child: const Text('Accept'),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: SizedBox(
                                                height: 48,
                                                child: OutlinedButton(
                                                  onPressed: busy
                                                      ? null
                                                      : () => respondToMatch(
                                                          linked.first,
                                                          'Reject',
                                                        ),
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                        foregroundColor: purple,
                                                        overlayColor:
                                                            Colors.transparent,
                                                        side: const BorderSide(
                                                          color: purple,
                                                          width: 1,
                                                        ),
                                                      ),
                                                  child: const Text('Reject'),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                  if (linked.first['owner'] != null &&
                                      linked.first['match_status'] !=
                                          'Pending' &&
                                      linked.first['cancelled'] != true &&
                                      linked.first['cancelled'] != 1)
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton.icon(
                                        onPressed: () => openDonutChat(
                                          context,
                                          widget.api,
                                          '/chats/exchange/${linked.first['id']}',
                                        ),
                                        icon: const Icon(
                                          Icons.chat_bubble_outline,
                                        ),
                                        label: const Text('Message'),
                                      ),
                                    ),
                                  if (linked.first['match_status'] ==
                                          'Confirmed' &&
                                      !exchangeFlag(
                                        linked.first['my_finished'],
                                      ))
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton.icon(
                                        onPressed: busy
                                            ? null
                                            : () => markFinished(linked.first),
                                        icon: const Icon(
                                          Icons.check_circle_outline,
                                        ),
                                        label: const Text('Mark as finished'),
                                      ),
                                    ),
                                ],
                              )
                            : Row(
                                children: [
                                  SizedBox.square(
                                    dimension: 64,
                                    child: ItemPhoto(
                                      item,
                                      radius: 12,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      value(item, 'title'),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                  if (!exchanged && item['recipient'] == null)
                                    IconButton(
                                      tooltip: 'Remove from exchange pool',
                                      onPressed: busy
                                          ? null
                                          : () => removeContribution(item),
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: muted,
                                      ),
                                    ),
                                  const SizedBox(width: 8),
                                  if (exchanged)
                                    const Pill('Exchanged', color: green)
                                  else if (value(item, 'image').isEmpty)
                                    const Tooltip(
                                      message: 'This older item has no photo. Add a new item with a photo to exchange.',
                                      child: Pill('No photo', color: muted),
                                    )
                                  else if (item['waiting'] == true ||
                                      item['waiting'] == 1)
                                    const Pill('Waiting', color: purple)
                                  else
                                    FilledButton(
                                      onPressed: busy
                                          ? null
                                          : () => match(item),
                                      child: const Text("Let's swap"),
                                    ),
                                ],
                              ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                for (final item in matches.where(
                  (m) => !contributions.any(
                    (c) =>
                        m['contribution'] != null &&
                        m['contribution'].toString() == c['id'].toString(),
                  ),
                )) ...[
                  Panel(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        _SwapMatchedCard(given: null, received: item),
                        if (item['cancelled'] == true || item['cancelled'] == 1)
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Pill(
                              'Cancelled by admin',
                              color: Colors.red,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
      ),
    ],
  );
}

class _SwapMatchedCard extends StatelessWidget {
  const _SwapMatchedCard({required this.given, required this.received});
  final RowData? given;
  final RowData received;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox.square(
        dimension: 56,
        child: given == null
            ? const DecoratedBox(
                decoration: BoxDecoration(
                  color: field,
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                ),
                child: Icon(Icons.inventory_2_outlined, color: muted),
              )
            : ItemPhoto(given!, radius: 12, fit: BoxFit.cover),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Your item',
              style: TextStyle(fontSize: 11, color: muted),
            ),
            Text(
              given == null ? 'Unavailable' : value(given!, 'title'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 6),
        child: Icon(Icons.swap_horiz_rounded, color: purple, size: 27),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'You received',
              style: TextStyle(fontSize: 11, color: muted),
            ),
            Text(
              value(received, 'title'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      SizedBox.square(
        dimension: 56,
        child: ItemPhoto(received, radius: 12, fit: BoxFit.cover),
      ),
    ],
  );
}

class Contribution extends StatefulWidget {
  const Contribution({super.key, required this.api, this.pickPhoto});
  final Api api;
  final Future<String?> Function()? pickPhoto;
  @override
  State<Contribution> createState() => _ContributionState();
}

class _ContributionState extends State<Contribution> {
  final title = TextEditingController();
  final description = TextEditingController();
  String? photo;
  String? error;
  bool busy = false;
  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> choosePhoto() async {
    try {
      String? result;
      if (widget.pickPhoto != null) {
        result = await widget.pickPhoto!();
      } else {
        final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 80,
        );
        if (picked == null) return;
        final bytes = await picked.readAsBytes();
        if (bytes.length > 2000000 || bytes.length < 12) {
          throw const ApiException('Choose an image smaller than 2 MB.');
        }
        final mime = switch (bytes) {
          [255, 216, ...] => 'jpeg',
          [137, 80, 78, 71, ...] => 'png',
          [82, 73, 70, 70, _, _, _, _, 87, 69, 66, 80, ...] => 'webp',
          _ => throw const ApiException('Choose a JPEG, PNG or WebP image.'),
        };
        result = 'data:image/$mime;base64,${base64Encode(bytes)}';
      }
      if (result != null && mounted) {
        setState(() {
          photo = result;
          error = null;
        });
      }
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    }
  }

  Future<void> submit() async {
    if (busy) return;
    if (photo == null || title.text.trim().isEmpty) {
      setState(() => error = 'Add a photo and enter an item name.');
      return;
    }
    if (title.text.trim().length > 120 ||
        description.text.trim().length > 2000) {
      setState(
        () => error = 'Use up to 120 characters for the name and 2000 for the description.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.send('/exchange', {
        'title': title.text.trim(),
        'description': description.text.trim(),
        'image': photo,
      });
      if (mounted) {
        notice(context, 'Item saved. Select Let\'s Swap to join the matching queue.');
        Navigator.pop(context);
      }
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Contribute Item')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Heading('Share a surprise'),
              const SizedBox(height: 6),
              const Text(
                'Add a photo and name for your item.',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 18),
              InkWell(
                onTap: busy ? null : choosePhoto,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  height: 190,
                  decoration: BoxDecoration(
                    color: lavender,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: photo == null
                      ? const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              color: purple,
                              size: 38,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Upload Image',
                              style: TextStyle(
                                color: purple,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            ItemPhoto({'image': photo}, fit: BoxFit.contain),
                            const Positioned(
                              right: 12,
                              bottom: 12,
                              child: CircleAvatar(
                                backgroundColor: Colors.white,
                                child: Icon(Icons.edit_outlined, color: purple),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 18),
              const FieldLabel('Item Name'),
              input(title, 'Item name'),
              const SizedBox(height: 14),
              const FieldLabel('Remark (optional)'),
              input(description, 'Describe your item', lines: 3),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 20),
              PrimaryButton(
                busy ? 'Saving…' : 'Confirm',
                busy ? null : submit,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class CartoonDonut extends StatelessWidget {
  const CartoonDonut({super.key, this.size = 126});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'A colourful donut',
    child: CustomPaint(
      size: Size.square(size),
      painter: _CartoonDonutPainter(),
    ),
  );
}

class _CartoonDonutPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 140, size.height / 140);
    const center = Offset(70, 70);
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: center, radius: 61))
      ..addOval(Rect.fromCircle(center: center, radius: 21));
    canvas.drawPath(
      ring,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffffd471), Color(0xffe69a2c)],
        ).createShader(const Rect.fromLTWH(9, 9, 122, 122)),
    );
    canvas.drawArc(
      const Rect.fromLTWH(14, 12, 112, 112),
      .32,
      2.5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0x77b86d18),
    );
    final icing = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(10, 71)
      ..cubicTo(10, 33, 34, 9, 70, 9)
      ..cubicTo(106, 9, 130, 33, 130, 70)
      ..cubicTo(130, 76, 128, 81, 123, 81)
      ..cubicTo(116, 81, 118, 69, 111, 69)
      ..cubicTo(104, 69, 108, 91, 99, 91)
      ..cubicTo(90, 91, 95, 76, 87, 77)
      ..cubicTo(81, 77, 82, 84, 74, 84)
      ..cubicTo(66, 84, 66, 78, 60, 78)
      ..cubicTo(51, 78, 55, 93, 46, 93)
      ..cubicTo(38, 93, 42, 75, 34, 75)
      ..cubicTo(27, 75, 29, 84, 22, 84)
      ..cubicTo(14, 84, 10, 79, 10, 71)
      ..close()
      ..addOval(Rect.fromCircle(center: center, radius: 21));
    canvas.drawPath(icing, Paint()..color = const Color(0xffff9db1));
    canvas.drawArc(
      const Rect.fromLTWH(17, 15, 106, 106),
      3.65,
      1.25,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x88ffe3e7),
    );
    const sprinkles = <(double, double, double, Color)>[
      (35, 39, -.6, Color(0xff50b9c1)),
      (51, 25, .4, Color(0xffffe889)),
      (72, 22, -.2, Color(0xffe36582)),
      (95, 30, .6, Color(0xff64bfd1)),
      (112, 47, -.6, Color(0xffffe889)),
      (119, 64, .3, Color(0xffe36582)),
      (25, 59, .5, Color(0xffffe889)),
      (38, 68, -.4, Color(0xffe36582)),
      (103, 61, .3, Color(0xfff9e1f2)),
      (55, 42, .7, Color(0xff64bfd1)),
      (87, 44, -.5, Color(0xffffe889)),
      (21, 75, .7, Color(0xff64bfd1)),
    ];
    for (final (x, y, angle, color) in sprinkles) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-2, -5, 4, 10),
          const Radius.circular(3),
        ),
        Paint()..color = color,
      );
      canvas.restore();
    }
    canvas.drawCircle(
      center,
      21,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0x66c7772a),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ExchangeReveal extends StatefulWidget {
  const ExchangeReveal({
    super.key,
    required this.api,
    required this.contributionId,
  });
  final Api api;
  final int contributionId;
  @override
  State<ExchangeReveal> createState() => _ExchangeRevealState();
}

class _ExchangeRevealState extends State<ExchangeReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController rotation;
  RowData? result;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    rotation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    findMatch();
  }

  @override
  void dispose() {
    rotation.dispose();
    super.dispose();
  }

  Future<void> findMatch() async {
    try {
      final values = await Future.wait<dynamic>([
        widget.api.send('/exchange/match', {
          'contribution': widget.contributionId,
        }),
        Future<void>.delayed(const Duration(milliseconds: 1400)),
      ]);
      if (!mounted) return;
      rotation.stop();
      setState(() {
        result = values.first as RowData;
        loading = false;
      });
    } catch (ex) {
      if (!mounted) return;
      rotation.stop();
      setState(() {
        error = ex.toString();
        loading = false;
      });
    }
  }

  Future<void> decide(String decision) async {
    if (loading) return;
    final ok = await confirm(
      context,
      decision == 'Accept' ? 'Accept this exchange?' : 'Reject this exchange?',
      decision == 'Accept'
          ? 'The exchange is confirmed when both users accept.'
          : 'Both users will be notified and can choose to join the queue again.',
    );
    if (!ok || !mounted) return;
    setState(() => loading = true);
    try {
      await widget.api.send(
        '/exchange/matches/${result!['match_id']}/decision',
        {'decision': decision},
      );
      if (mounted) Navigator.pop(context);
    } catch (ex) {
      if (mounted) {
        setState(() => loading = false);
        notice(context, ex.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !loading,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Blind Donut Exchange'),
        automaticallyImplyLeading: !loading,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (loading) ...[
                  Center(
                    child: RotationTransition(
                      turns: rotation,
                      child: const CartoonDonut(size: 180),
                    ),
                  ),
                  const SizedBox(height: 26),
                  const Text(
                    'Finding your surprise…',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ink,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Looking for an item from another user.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted),
                  ),
                ] else if (result?['waiting'] == true) ...[
                  const Icon(
                    Icons.hourglass_top_rounded,
                    size: 72,
                    color: purple,
                  ),
                  const SizedBox(height: 18),
                  const Center(child: Heading('Waiting for a match', size: 23)),
                  const SizedBox(height: 12),
                  const Text(
                    'Your item is in the queue. We will notify you when another user joins.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 22),
                  PrimaryButton('Done', () => Navigator.pop(context)),
                ] else if (error != null) ...[
                  const Icon(
                    Icons.card_giftcard_outlined,
                    size: 72,
                    color: purple,
                  ),
                  const SizedBox(height: 20),
                  const Heading('No match this time', size: 23),
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: muted, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'If the connection was interrupted, check Your Matches before trying again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  const SizedBox(height: 22),
                  PrimaryButton(
                    'Back to Exchange',
                    () => Navigator.pop(context),
                  ),
                ] else ...[
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.2, end: 1),
                    duration: const Duration(milliseconds: 750),
                    curve: Curves.elasticOut,
                    builder: (context, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: const Icon(
                      Icons.card_giftcard_rounded,
                      size: 100,
                      color: purple,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'You found a surprise!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: ink,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Panel(
                    child: Column(
                      children: [
                        SizedBox(
                          height: 210,
                          width: double.infinity,
                          child: ItemPhoto(
                            result!,
                            radius: 16,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          value(result!, 'title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                        if (value(result!, 'description').isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            value(result!, 'description'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (result?['match_id'] != null) ...[
                    const Text(
                      'Awaiting confirmation from both users.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final buttonWidth = (constraints.maxWidth - 12) / 2;
                        final buttonStyle = OutlinedButton.styleFrom(
                          foregroundColor: purple,
                          overlayColor: Colors.transparent,
                          side: const BorderSide(color: purple, width: 1),
                          minimumSize: const Size(0, 48),
                        );
                        return Column(
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: buttonWidth,
                                  height: 48,
                                  child: OutlinedButton(
                                    onPressed: loading
                                        ? null
                                        : () => decide('Accept'),
                                    style: buttonStyle,
                                    child: const Text('Accept'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  width: buttonWidth,
                                  height: 48,
                                  child: OutlinedButton(
                                    onPressed: loading
                                        ? null
                                        : () => decide('Reject'),
                                    style: buttonStyle,
                                    child: const Text('Reject'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ] else
                    PrimaryButton('Done', () => Navigator.pop(context)),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Widget sectionHeader(
  String title,
  IconData icon,
  Color color,
  VoidCallback refresh,
) => Panel(
  child: Row(
    children: [
      CircleAvatar(
        backgroundColor: color.withValues(alpha: .12),
        child: Icon(icon, color: color),
      ),
      const SizedBox(width: 12),
      Expanded(child: Heading(title, size: 22)),
      IconButton(
        tooltip: 'Refresh',
        onPressed: refresh,
        icon: const Icon(Icons.refresh),
      ),
    ],
  ),
);

Future<void> openDonutChat(BuildContext context, Api api, String path) async {
  try {
    final chat = await api.send(path);
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => DonutChatPage(api: api, chat: chat),
      ),
    );
  } catch (ex) {
    if (context.mounted) notice(context, ex.toString());
  }
}

class DonutInbox extends StatefulWidget {
  const DonutInbox({super.key, required this.api});
  final Api api;
  @override
  State<DonutInbox> createState() => _DonutInboxState();
}

class _DonutInboxState extends State<DonutInbox> {
  late Future<List<RowData>> data;
  late Future<List<RowData>> friendRequests;
  late Future<List<RowData>> friends;
  @override
  void initState() {
    super.initState();
    data = widget.api.rows('/chats');
    friendRequests = widget.api.rows('/friend-requests');
    friends = widget.api.rows('/friends');
  }

  void refresh() => setState(() {
    data = widget.api.rows('/chats');
    friendRequests = widget.api.rows('/friend-requests');
    friends = widget.api.rows('/friends');
  });
  Future<void> decideFriend(RowData row, String decision) async {
    if (!await confirm(
      context,
      decision == 'Accept'
          ? 'Accept friend request?'
          : 'Reject friend request?',
      '${decision == 'Accept' ? 'Become friends with' : 'Decline the friend request from'} ${row['name']}?',
    ))
      return;
    try {
      await widget.api.send('/friend-requests/${row['requester']}/decision', {
        'decision': decision,
      });
      if (mounted) {
        notice(
          context,
          decision == 'Accept'
              ? 'Friend request accepted.'
              : 'Friend request declined.',
        );
        refresh();
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Messages'),
      actions: [
        IconButton(onPressed: refresh, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: Column(
      children: [
        FutureBuilder<List<RowData>>(
          future: friendRequests,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return ListTile(
                title: const Text('Could not load friend requests.'),
                trailing: TextButton(
                  onPressed: refresh,
                  child: const Text('Retry'),
                ),
              );
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const SizedBox.shrink();
            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: ListView(
                shrinkWrap: true,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      'Friend requests',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  for (final row in rows)
                    ListTile(
                      title: Text(value(row, 'name')),
                      subtitle: const Text('Wants to be your friend'),
                      trailing: Wrap(
                        spacing: 4,
                        children: [
                          IconButton(
                            tooltip: 'Accept friend request',
                            onPressed: () => decideFriend(row, 'Accept'),
                            icon: const Icon(Icons.check, color: purple),
                          ),
                          IconButton(
                            tooltip: 'Reject friend request',
                            onPressed: () => decideFriend(row, 'Reject'),
                            icon: const Icon(Icons.close, color: muted),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        FutureBuilder<List<RowData>>(
          future: friends,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return ListTile(
                title: const Text('Could not load friends.'),
                trailing: TextButton(
                  onPressed: refresh,
                  child: const Text('Retry'),
                ),
              );
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) return const SizedBox.shrink();
            return ExpansionTile(
              title: Text('Friends (${rows.length})'),
              leading: const Icon(Icons.people_outline, color: purple),
              children: [
                for (final friend in rows)
                  ListTile(
                    leading: CircleAvatar(
                      child: Text(initials(value(friend, 'name'))),
                    ),
                    title: Text(value(friend, 'name')),
                  ),
              ],
            );
          },
        ),
        Expanded(
          child: AsyncBody<List<RowData>>(
            future: data,
            onRetry: refresh,
            builder: (rows) => rows.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [Empty('No messages yet.')],
                    ),
                  )
                : ListView(
                    children: [
                      for (final row in rows)
                        ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: lavender,
                            child: Icon(
                              Icons.chat_bubble_outline,
                              color: purple,
                            ),
                          ),
                          title: Text(value(row, 'other_name')),
                          subtitle: Text(
                            '${row['request_status'] == 'Pending' && (row['request_incoming'] == true || row['request_incoming'] == 1) ? 'Message request · ' : ''}${value(row, 'title')} · ${value(row, 'last_message').isEmpty ? 'Photo' : value(row, 'last_message')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: (int.tryParse('${row['unread']}') ?? 0) > 0
                              ? const Icon(
                                  Icons.circle,
                                  color: purple,
                                  size: 10,
                                )
                              : null,
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    DonutChatPage(api: widget.api, chat: row),
                              ),
                            );
                            if (mounted) refresh();
                          },
                        ),
                    ],
                  ),
          ),
        ),
      ],
    ),
  );
}

class DonutChatPage extends StatefulWidget {
  const DonutChatPage({
    super.key,
    required this.api,
    required this.chat,
    this.pickPhoto,
  });
  final Api api;
  final RowData chat;
  final Future<String?> Function()? pickPhoto;
  @override
  State<DonutChatPage> createState() => _DonutChatPageState();
}

class _DonutChatPageState extends State<DonutChatPage> {
  final text = TextEditingController();
  late Future<List<RowData>> data;
  Timer? timer;
  late Future<RowData> requestState;
  bool sending = false;
  String get path => '/chats/${widget.chat['id']}/messages';
  @override
  void initState() {
    super.initState();
    data = widget.api.rows(path);
    requestState = widget.api
        .call('/chats/${widget.chat['id']}/state')
        .then((v) => v as RowData);
    timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted)
        setState(() {
          data = widget.api.rows(path);
          requestState = widget.api
              .call('/chats/${widget.chat['id']}/state')
              .then((v) => v as RowData);
        });
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    text.dispose();
    super.dispose();
  }

  Future<void> send({String? image}) async {
    final content = text.text.trim();
    if (sending || (content.isEmpty && image == null)) return;
    setState(() => sending = true);
    try {
      await widget.api.send(path, {'text': content, 'image': image});
      if (mounted) {
        text.clear();
        setState(() {
          data = widget.api.rows(path);
          requestState = widget.api
              .call('/chats/${widget.chat['id']}/state')
              .then((v) => v as RowData);
        });
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> respondRequest(String action) async {
    if (sending) return;
    final ok = await confirm(
      context,
      action == 'Add friend'
          ? 'Send friend request?'
          : '${action} message request?',
      action == 'Add friend'
          ? 'Accept this conversation and send the other user a friend request?'
          : action == 'Accept'
          ? 'Allow this user to continue messaging you?'
          : 'Reject this message request? Neither of you can send messages in this conversation.',
    );
    if (!ok || !mounted) return;
    setState(() => sending = true);
    try {
      await widget.api.send('/chats/${widget.chat['id']}/request', {
        'action': action,
      });
      if (mounted) {
        setState(() {
          requestState = widget.api
              .call('/chats/${widget.chat['id']}/state')
              .then((v) => v as RowData);
        });
        notice(
          context,
          action == 'Add friend'
              ? 'Friend request sent.'
              : action == 'Accept'
              ? 'Message request accepted.'
              : 'Message request rejected.',
        );
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> photo() async {
    try {
      if (widget.pickPhoto != null) {
        final image = await widget.pickPhoto!();
        if (image != null) await send(image: image);
        return;
      }
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 80,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length < 12 || bytes.length > 2000000) {
        throw const ApiException('Choose an image smaller than 2 MB.');
      }
      final mime = switch (bytes) {
        [255, 216, ...] => 'jpeg',
        [137, 80, 78, 71, ...] => 'png',
        [82, 73, 70, 70, _, _, _, _, 87, 69, 66, 80, ...] => 'webp',
        _ => throw const ApiException('Choose a JPEG, PNG or WebP image.'),
      };
      await send(image: 'data:image/$mime;base64,${base64Encode(bytes)}');
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    }
  }

  Future<void> openProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            ChatUserProfilePage(api: widget.api, chatId: widget.chat['id']),
      ),
    );
    if (mounted) {
      setState(() {
        requestState = widget.api
            .call('/chats/${widget.chat['id']}/state')
            .then((value) => value as RowData);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Tooltip(
        message: 'View profile',
        child: InkWell(
          onTap: openProfile,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              value(widget.chat, 'other_name').isEmpty
                  ? 'Chat'
                  : value(widget.chat, 'other_name'),
            ),
          ),
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'View profile',
          onPressed: openProfile,
          icon: const Icon(Icons.person_outline_rounded),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: AsyncBody<List<RowData>>(
              future: data,
              onRetry: () => setState(() {
                data = widget.api.rows(path);
              }),
              builder: (rows) => rows.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [Empty('Say hello!')],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final m in rows)
                          Align(
                            alignment: (m['mine'] == true || m['mine'] == 1)
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 5),
                              padding: const EdgeInsets.all(12),
                              constraints: const BoxConstraints(maxWidth: 260),
                              decoration: BoxDecoration(
                                color: (m['mine'] == true || m['mine'] == 1)
                                    ? lavender
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (value(m, 'image').isNotEmpty)
                                    SizedBox(
                                      width: 210,
                                      height: 170,
                                      child: ItemPhoto(
                                        m,
                                        fit: BoxFit.contain,
                                        radius: 10,
                                      ),
                                    ),
                                  if (value(m, 'text').isNotEmpty)
                                    Text(value(m, 'text')),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
          FutureBuilder<RowData>(
            future: requestState,
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Could not load message request.'),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          requestState = widget.api
                              .call('/chats/${widget.chat['id']}/state')
                              .then((v) => v as RowData);
                        }),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              if (!snapshot.hasData)
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                );
              final state = snapshot.data!;
              final status = value(state, 'status');
              final incoming =
                  state['incoming'] == true || state['incoming'] == 1;
              if (status == 'Pending' && incoming)
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Message request',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: sending
                                ? null
                                : () => respondRequest('Accept'),
                            child: const Text('Accept'),
                          ),
                          OutlinedButton(
                            onPressed: sending
                                ? null
                                : () => respondRequest('Reject'),
                            child: const Text('Reject'),
                          ),
                          OutlinedButton(
                            onPressed: sending
                                ? null
                                : () => respondRequest('Add friend'),
                            child: const Text('Add to friend'),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              if (status == 'Pending')
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Waiting for the other user to accept your message request.',
                    textAlign: TextAlign.center,
                  ),
                );
              if (status == 'Rejected')
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'This message request was declined.',
                    textAlign: TextAlign.center,
                  ),
                );
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: sending ? null : photo,
                      tooltip: 'Send photo',
                      icon: const Icon(Icons.image_outlined, color: purple),
                    ),
                    Expanded(
                      child: TextField(
                        controller: text,
                        maxLength: 2000,
                        decoration: const InputDecoration(
                          hintText: 'Write a message',
                          counterText: '',
                        ),
                        onSubmitted: (_) => send(),
                      ),
                    ),
                    IconButton(
                      onPressed: sending ? null : () => send(),
                      tooltip: 'Send message',
                      icon: const Icon(Icons.send_rounded, color: purple),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}

class ChatUserProfilePage extends StatefulWidget {
  const ChatUserProfilePage({
    super.key,
    required this.api,
    required this.chatId,
  });
  final Api api;
  final Object? chatId;
  @override
  State<ChatUserProfilePage> createState() => _ChatUserProfilePageState();
}

class _ChatUserProfilePageState extends State<ChatUserProfilePage> {
  late Future<RowData> profile;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    profile = load();
  }

  Future<RowData> load() async =>
      await widget.api.call('/chats/${widget.chatId}/profile') as RowData;
  void refresh() => setState(() {
    profile = load();
  });

  Future<void> sendRequest() async {
    if (busy) return;
    setState(() {
      busy = true;
    });
    try {
      await widget.api.send('/chats/${widget.chatId}/friend-request');
      if (mounted) {
        refresh();
        notice(context, 'Friend request sent.');
      }
    } catch (ex) {
      if (mounted) {
        refresh();
        notice(context, ex.toString());
      }
    } finally {
      if (mounted)
        setState(() {
          busy = false;
        });
    }
  }

  Future<void> respond(RowData user, String decision) async {
    if (busy) return;
    setState(() {
      busy = true;
    });
    try {
      await widget.api.send('/friend-requests/${user['id']}/decision', {
        'decision': decision,
      });
      if (mounted) {
        refresh();
        notice(
          context,
          decision == 'Accept'
              ? 'Friend request accepted.'
              : 'Friend request declined.',
        );
      }
    } catch (ex) {
      if (mounted) {
        refresh();
        notice(context, ex.toString());
      }
    } finally {
      if (mounted)
        setState(() {
          busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: SafeArea(
      child: AsyncBody<RowData>(
        future: profile,
        onRetry: refresh,
        builder: (user) {
          final name = value(user, 'name');
          final raw = value(user, 'profile_image');
          ImageProvider? photo;
          if (raw.startsWith('data:image/') && raw.contains(',')) {
            try {
              photo = MemoryImage(base64Decode(raw.split(',').last));
            } on FormatException {
              photo = null;
            }
          }
          final status = value(user, 'friend_status');
          final incoming =
              user['friend_incoming'] == true || user['friend_incoming'] == 1;
          final verified = user['verified'] == true || user['verified'] == 1;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: CircleAvatar(
                        radius: 42,
                        backgroundColor: lavender,
                        backgroundImage: photo,
                        child: photo == null
                            ? Text(
                                initials(name),
                                style: const TextStyle(
                                  color: purple,
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                    if (verified) ...[
                      const SizedBox(height: 8),
                      const Center(
                        child: Pill('✓ Verified Student', color: green),
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (status == 'Accepted')
                      const Center(child: Pill('Friends', color: green))
                    else if (status == 'Pending' && incoming) ...[
                      const Text(
                        'Friend request received',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              onPressed: busy
                                  ? null
                                  : () => respond(user, 'Accept'),
                              child: const Text('Accept'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: busy
                                  ? null
                                  : () => respond(user, 'Reject'),
                              child: const Text('Reject'),
                            ),
                          ),
                        ],
                      ),
                    ] else if (status == 'Pending')
                      const Center(
                        child: Text(
                          'Friend request sent',
                          style: TextStyle(color: muted),
                        ),
                      )
                    else if (value(user, 'message_status') != 'Accepted')
                      const Center(
                        child: Text(
                          'Accept the message request before adding a friend.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted),
                        ),
                      )
                    else
                      FilledButton.icon(
                        onPressed: busy ? null : sendRequest,
                        icon: const Icon(Icons.person_add_alt_1),
                        label: const Text('Add Friend'),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
