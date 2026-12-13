part of 'main.dart';

const adminNavy = Color(0xff183a5e);
const adminBlue = Color(0xff347fb7);
const adminLight = Color(0xffedf2f7);
const adminOrange = Color(0xffed8c50);

class AdminLogo extends StatelessWidget {
  const AdminLogo({super.key, this.width = 170});
  final double width;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: 46,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/donut_logo.png',
          fit: BoxFit.contain,
          color: Colors.white,
          colorBlendMode: BlendMode.srcIn,
          semanticLabel: 'Donut logo',
        ),
        ClipRect(
          clipper: const _AdminDonutClipper(),
          child: ExcludeSemantics(
            child: Image.asset('assets/donut_logo.png', fit: BoxFit.contain),
          ),
        ),
      ],
    ),
  );
}

class _AdminDonutClipper extends CustomClipper<Rect> {
  const _AdminDonutClipper();
  @override
  Rect getClip(Size size) {
    const aspectRatio = 2172 / 724;
    final imageWidth = size.width < size.height * aspectRatio
        ? size.width
        : size.height * aspectRatio;
    final left = (size.width - imageWidth) / 2;
    return Rect.fromLTRB(
      left + imageWidth * .229,
      0,
      left + imageWidth * .423,
      size.height,
    );
  }

  @override
  bool shouldReclip(covariant _AdminDonutClipper oldClipper) => false;
}

class AdminDonutMark extends StatelessWidget {
  const AdminDonutMark({super.key});
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 42,
    child: ClipRect(
      child: OverflowBox(
        alignment: const Alignment(-.43, 0),
        maxWidth: 200,
        maxHeight: 67,
        child: Image.asset(
          'assets/donut_logo.png',
          width: 200,
          height: 67,
          fit: BoxFit.contain,
          semanticLabel: 'Donut',
        ),
      ),
    ),
  );
}

class AdminHome extends StatefulWidget {
  const AdminHome({
    super.key,
    required this.api,
    required this.logout,
    this.darkMode = false,
    this.onDarkModeChanged,
  });
  final Api api;
  final Future<void> Function() logout;
  final bool darkMode;
  final ValueChanged<bool>? onDarkModeChanged;
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int tab = 0;
  bool? collapsedOverride;
  late Future<RowData> administrator;

  @override
  void initState() {
    super.initState();
    administrator = widget.api
        .call('/admin/profile')
        .then((data) => data as RowData);
  }

  ImageProvider? adminPhoto(RowData? profile) {
    final image = profile == null ? '' : value(profile, 'profile_image');
    if (!image.startsWith('data:image/') || !image.contains(',')) return null;
    try {
      return MemoryImage(base64Decode(image.split(',').last));
    } on FormatException {
      return null;
    }
  }

  Future<void> editAccount() async {
    try {
      final profile = await widget.api.call('/admin/profile') as RowData;
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => AdminProfileEditor(api: widget.api, profile: profile),
      );
      if (saved == true && mounted) {
        setState(() {
          administrator = widget.api
              .call('/admin/profile')
              .then((data) => data as RowData);
        });
        notice(context, 'Profile updated.');
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    }
  }

  void showAccountDetails() {
    Future<dynamic> profile = widget.api.call('/admin/profile');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Account details'),
          content: SizedBox(
            width: 360,
            child: FutureBuilder<dynamic>(
              future: profile,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(snapshot.error.toString()),
                      TextButton(
                        onPressed: () => refresh(() {
                          profile = widget.api.call('/admin/profile');
                        }),
                        child: const Text('Retry'),
                      ),
                    ],
                  );
                }
                final account = snapshot.data as RowData;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: CircleAvatar(
                        radius: 30,
                        backgroundColor: adminLight,
                        backgroundImage: adminPhoto(account),
                        child: adminPhoto(account) == null
                            ? const Icon(
                                Icons.person_outline,
                                color: adminNavy,
                                size: 30,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text('Name', style: TextStyle(color: muted)),
                    Text(value(account, 'name')),
                    const SizedBox(height: 16),
                    const Text('Email', style: TextStyle(color: muted)),
                    SelectableText(value(account, 'email')),
                    const SizedBox(height: 16),
                    const Text('Role', style: TextStyle(color: muted)),
                    const Text('Administrator'),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Widget content() => switch (tab) {
    1 => Moderation(api: widget.api, users: true, forceDesktop: true),
    2 => AdminCategories(api: widget.api),
    3 => AdminConditionRates(api: widget.api),
    4 => Moderation(api: widget.api, users: false, forceDesktop: true),
    5 => Records(api: widget.api, admin: true),
    6 => AdminExchanges(api: widget.api),
    7 => AdminSupport(api: widget.api),
    _ => Dashboard(api: widget.api, logout: widget.logout),
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = collapsedOverride ?? constraints.maxWidth < 800;
      const labels = [
        'Dashboard',
        'Users',
        'Categories',
        'Condition Rates',
        'Listings',
        'Transactions',
        'Exchanges',
        'Support',
      ];
      const icons = [
        Icons.dashboard_rounded,
        Icons.groups_rounded,
        Icons.category_outlined,
        Icons.tune_rounded,
        Icons.inventory_2_rounded,
        Icons.receipt_long_rounded,
        Icons.card_giftcard_rounded,
        Icons.support_agent_rounded,
      ];
      return Scaffold(
        body: Row(
          children: [
            SizedBox(
              width: compact ? 72 : 248,
              child: Material(
                color: adminNavy,
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          compact ? 8 : 24,
                          24,
                          compact ? 8 : 24,
                          4,
                        ),
                        child: Center(
                          child: compact
                              ? const AdminDonutMark()
                              : const AdminLogo(width: 180),
                        ),
                      ),
                      if (!compact)
                        const Padding(
                          padding: EdgeInsets.fromLTRB(12, 4, 12, 30),
                          child: Text(
                            'ADMIN PORTAL',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xffa7bed1),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 26),
                      Expanded(
                        child: ListView(
                          padding: EdgeInsets.zero,
                          children: [
                            for (var i = 0; i < labels.length; i++)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                child: compact
                                    ? IconButton(
                                        tooltip: labels[i],
                                        onPressed: () =>
                                            setState(() => tab = i),
                                        style: IconButton.styleFrom(
                                          backgroundColor: tab == i
                                              ? const Color(0xff315879)
                                              : Colors.transparent,
                                          foregroundColor: tab == i
                                              ? Colors.white
                                              : const Color(0xffc8d7e5),
                                        ),
                                        icon: Icon(icons[i]),
                                      )
                                    : ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 2,
                                            ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        selected: tab == i,
                                        selectedTileColor: const Color(
                                          0xff315879,
                                        ),
                                        selectedColor: Colors.white,
                                        textColor: const Color(0xffc8d7e5),
                                        iconColor: const Color(0xffc8d7e5),
                                        leading: Icon(icons[i]),
                                        title: Text(
                                          labels[i],
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        onTap: () => setState(() => tab = i),
                                      ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: ListTile(
                          contentPadding: compact ? EdgeInsets.zero : null,
                          leading: const Icon(
                            Icons.logout_rounded,
                            color: Color(0xffc8d7e5),
                          ),
                          title: compact
                              ? null
                              : const Text(
                                  'Log Out',
                                  style: TextStyle(color: Color(0xffc8d7e5)),
                                ),
                          onTap: () async {
                            try {
                              await widget.logout();
                            } catch (ex) {
                              if (context.mounted) {
                                notice(context, ex.toString());
                              }
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    decoration: BoxDecoration(
                      color: widget.darkMode
                          ? const Color(0xff1b2634)
                          : Colors.white,
                      border: Border(
                        bottom: BorderSide(
                          color: widget.darkMode
                              ? const Color(0xff354355)
                              : const Color(0xffe4ebf1),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: compact
                              ? 'Expand navigation'
                              : 'Collapse navigation',
                          onPressed: () =>
                              setState(() => collapsedOverride = !compact),
                          icon: Icon(
                            compact
                                ? Icons.menu_rounded
                                : Icons.menu_open_rounded,
                          ),
                          color: widget.darkMode ? Colors.white : adminNavy,
                        ),
                        const Spacer(),
                        PopupMenuButton<String>(
                          tooltip: 'Administrator account',
                          onSelected: (choice) {
                            if (choice == 'profile') {
                              showAccountDetails();
                            } else if (choice == 'edit') {
                              editAccount();
                            } else if (choice == 'dark') {
                              widget.onDarkModeChanged?.call(!widget.darkMode);
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'profile',
                              child: ListTile(
                                leading: Icon(Icons.person_outline),
                                title: Text('Profile'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'edit',
                              child: ListTile(
                                leading: Icon(Icons.edit_outlined),
                                title: Text('Edit Profile'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            PopupMenuItem(
                              value: 'dark',
                              child: Row(
                                children: [
                                  const Icon(Icons.dark_mode_outlined),
                                  const SizedBox(width: 16),
                                  const Expanded(child: Text('Dark Mode')),
                                  IgnorePointer(
                                    child: Switch(
                                      value: widget.darkMode,
                                      onChanged: (_) {},
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          child: FutureBuilder<RowData>(
                            future: administrator,
                            builder: (context, snapshot) {
                              final profile = snapshot.data;
                              final name = profile == null
                                  ? ''
                                  : value(profile, 'name').trim();
                              final photo = adminPhoto(profile);
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 19,
                                    backgroundColor: adminLight,
                                    backgroundImage: photo,
                                    child: photo == null
                                        ? const Icon(
                                            Icons.person_outline,
                                            size: 21,
                                            color: adminNavy,
                                          )
                                        : null,
                                  ),
                                  if (constraints.maxWidth >= 640) ...[
                                    const SizedBox(width: 10),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 160,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name.isEmpty
                                                ? 'Administrator'
                                                : name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: widget.darkMode
                                                  ? Colors.white
                                                  : adminNavy,
                                            ),
                                          ),
                                          const Text(
                                            'Admin',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.keyboard_arrow_down,
                                      color: widget.darkMode
                                          ? Colors.white70
                                          : adminNavy,
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1500),
                        child: SafeArea(child: content()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class AdminProfileEditor extends StatefulWidget {
  const AdminProfileEditor({
    super.key,
    required this.api,
    required this.profile,
  });
  final Api api;
  final RowData profile;
  @override
  State<AdminProfileEditor> createState() => _AdminProfileEditorState();
}

class _AdminProfileEditorState extends State<AdminProfileEditor> {
  late final name = TextEditingController(text: value(widget.profile, 'name'));
  final current = TextEditingController();
  final next = TextEditingController();
  final confirmation = TextEditingController();
  String? image;
  bool imageChanged = false;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    image = value(widget.profile, 'profile_image');
  }

  @override
  void dispose() {
    name.dispose();
    current.dispose();
    next.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> choosePhoto() async {
    try {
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
      if (mounted)
        setState(() {
          image = 'data:image/$mime;base64,${base64Encode(bytes)}';
          imageChanged = true;
          error = null;
        });
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    }
  }

  Future<void> save() async {
    if (busy) return;
    final newPassword = next.text;
    if (name.text.trim().isEmpty) {
      setState(() => error = 'Enter your name.');
      return;
    }
    if (newPassword.isNotEmpty ||
        current.text.isNotEmpty ||
        confirmation.text.isNotEmpty) {
      if (current.text.isEmpty) {
        setState(() => error = 'Enter your current password.');
        return;
      }
      if (newPassword.length < 12 || newPassword.length > 128) {
        setState(
          () => error = 'Use 12 to 128 characters for your new password.',
        );
        return;
      }
      if (newPassword != confirmation.text) {
        setState(() => error = 'New passwords do not match.');
        return;
      }
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.call(
        '/admin/profile',
        method: 'PUT',
        data: {
          'name': name.text.trim(),
          if (imageChanged) 'image': image,
          if (newPassword.isNotEmpty) ...{
            'currentPassword': current.text,
            'newPassword': newPassword,
          },
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ImageProvider? photo;
    if (image != null &&
        image!.startsWith('data:image/') &&
        image!.contains(',')) {
      try {
        photo = MemoryImage(base64Decode(image!.split(',').last));
      } on FormatException {
        photo = null;
      }
    }
    return AlertDialog(
      title: const Text('Edit Profile'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: CircleAvatar(
                  radius: 34,
                  backgroundImage: photo,
                  child: photo == null
                      ? const Icon(Icons.person_outline, size: 32)
                      : null,
                ),
              ),
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: busy ? null : choosePhoto,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Change photo'),
                    ),
                    if (image != null && image!.isNotEmpty)
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                image = null;
                                imageChanged = true;
                              }),
                        child: const Text('Remove photo'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: name,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Change password (optional)',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: current,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: next,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New password (at least 12 characters)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmation,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm new password',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}

class AdminTable extends StatefulWidget {
  const AdminTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.sortKeys,
    this.minWidth = 1280,
  });
  final List<String> columns;
  final List<DataRow> rows;
  final List<List<Object?>> sortKeys;
  final double minWidth;
  @override
  State<AdminTable> createState() => _AdminTableState();
}

class _AdminTableState extends State<AdminTable> {
  static const pageSize = 10;
  final ScrollController horizontalController = ScrollController();
  int page = 0;
  int? sortColumn;
  bool ascending = true;
  @override
  void dispose() {
    horizontalController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdminTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rows != widget.rows) page = 0;
    if (!listEquals(oldWidget.columns, widget.columns)) {
      sortColumn = null;
      ascending = true;
    }
  }

  int compareValues(Object? a, Object? b) {
    final aMissing = a == null || a.toString().isEmpty;
    final bMissing = b == null || b.toString().isEmpty;
    if (aMissing && bMissing) return 0;
    if (aMissing) return 1;
    if (bMissing) return -1;
    final result = a is num && b is num
        ? a.compareTo(b)
        : a.toString().toLowerCase().compareTo(b.toString().toLowerCase());
    return ascending ? result : -result;
  }

  void sortBy(int column) => setState(() {
    if (sortColumn == column) {
      ascending = !ascending;
    } else {
      sortColumn = column;
      ascending = true;
    }
    page = 0;
  });

  @override
  Widget build(BuildContext context) {
    final columns = widget.columns;
    final rows = widget.rows;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final indices = List<int>.generate(rows.length, (i) => i);
    if (sortColumn != null) {
      indices.sort((a, b) {
        final result = compareValues(
          widget.sortKeys[a][sortColumn!],
          widget.sortKeys[b][sortColumn!],
        );
        return result == 0 ? a.compareTo(b) : result;
      });
    }
    final start = page * pageSize;
    final end = (start + pageSize).clamp(0, rows.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              IconButton.outlined(
                tooltip: 'Previous page',
                onPressed: page > 0 ? () => setState(() => page--) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton.outlined(
                tooltip: 'Next page',
                onPressed: end < rows.length
                    ? () => setState(() => page++)
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
              Text(
                rows.isEmpty
                    ? 'No results'
                    : 'Showing results ${start + 1} to $end of ${rows.length}',
                style: const TextStyle(color: muted),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: dark ? const Color(0xff1b2634) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: dark ? const Color(0xff354355) : const Color(0xffe1e9ef),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth < widget.minWidth
                      ? widget.minWidth
                      : constraints.maxWidth;
                  double weight(String name) => switch (name) {
                    'ID' => .55,
                    'ITEM' => 1.9,
                    'EMAIL' => 2.4,
                    'NAME' || 'USERNAME' || 'BUYER' || 'SELLER' => 1.35,
                    'CREATED DATE' ||
                    'DATE CREATED' ||
                    'LAST LOGIN' ||
                    'REQUEST DATE' => 1.35,
                    'PAYMENT METHOD' || 'MEETUP LOCATION' => 1.5,
                    'CATEGORY' => 1.35,
                    'STATUS' => 1.6,
                    'PRICE' || 'DATE' => 1.0,
                    _ => 1.0,
                  };
                  return Scrollbar(
                    key: const ValueKey('admin-horizontal-scrollbar'),
                    controller: horizontalController,
                    thumbVisibility: true,
                    trackVisibility: true,
                    interactive: true,
                    thickness: 8,
                    notificationPredicate: (notification) =>
                        notification.metrics.axis == Axis.horizontal,
                    child: SingleChildScrollView(
                      key: const ValueKey('admin-horizontal-scrollview'),
                      controller: horizontalController,
                      primary: false,
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: width,
                        child: SingleChildScrollView(
                          child: DataTable(
                            horizontalMargin: 12,
                            columnSpacing: 12,
                            headingRowColor: WidgetStateProperty.all(
                              dark
                                  ? const Color(0xff263545)
                                  : const Color(0xfff4f7fa),
                            ),
                            columns: [
                              for (var col = 0; col < columns.length; col++)
                                DataColumn(
                                  columnWidth:
                                      columns[col] == 'ACTION' ||
                                          columns[col] == 'ACTIONS'
                                      ? const FixedColumnWidth(208)
                                      : FlexColumnWidth(weight(columns[col])),
                                  label: Flexible(
                                    child:
                                        columns[col] == 'ACTION' ||
                                            columns[col] == 'ACTIONS' ||
                                            columns[col] == 'PHOTO'
                                        ? Text(
                                            columns[col] == 'PHOTO'
                                                ? 'PHOTO'
                                                : 'ACTION',
                                            style: TextStyle(
                                              color: muted,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          )
                                        : Tooltip(
                                            message: 'Sort by ${columns[col]}',
                                            child: InkWell(
                                              onTap: () => sortBy(col),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      columns[col],
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        color: muted,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 2),
                                                  Icon(
                                                    sortColumn == col
                                                        ? (ascending
                                                              ? Icons
                                                                    .arrow_upward
                                                              : Icons
                                                                    .arrow_downward)
                                                        : Icons.unfold_more,
                                                    size: 14,
                                                    color: sortColumn == col
                                                        ? adminBlue
                                                        : muted,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                            ],
                            rows: [
                              for (var i = start; i < end; i++)
                                DataRow.byIndex(
                                  index: i,
                                  cells: rows[indices[i]].cells,
                                  color: WidgetStatePropertyAll(
                                    i.isOdd
                                        ? (dark
                                              ? const Color(0xff222f3f)
                                              : const Color(0xfff8fafc))
                                        : (dark
                                              ? const Color(0xff1b2634)
                                              : Colors.white),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Widget adminCell(String text) => Tooltip(
  message: text,
  child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
);

String adminDate(dynamic value) {
  if (value == null || value.toString().isEmpty) return '—';
  final text = value.toString().replaceFirst('T', ' ');
  return text.length >= 16 ? text.substring(0, 16) : text;
}

Widget adminAction(
  String label,
  IconData icon,
  VoidCallback? action, {
  bool danger = false,
}) => IconButton(
  tooltip: label,
  onPressed: action,
  visualDensity: VisualDensity.compact,
  constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
  padding: const EdgeInsets.all(6),
  style: IconButton.styleFrom(
    foregroundColor: danger ? const Color(0xffc43b64) : adminBlue,
    backgroundColor: const Color(0xffedf4fa),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  ),
  icon: Icon(icon, size: 18),
);

Widget adminPageHeader(String title, VoidCallback refresh) => Builder(
  builder: (context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : ink,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Refresh',
        onPressed: refresh,
        icon: const Icon(Icons.refresh),
      ),
    ],
  ),
);

Widget adminSearch(String hint, ValueChanged<String> changed) =>
    _AdminSearch(key: ValueKey(hint), hint: hint, changed: changed);

class _AdminSearch extends StatefulWidget {
  const _AdminSearch({super.key, required this.hint, required this.changed});
  final String hint;
  final ValueChanged<String> changed;
  @override
  State<_AdminSearch> createState() => _AdminSearchState();
}

class _AdminSearchState extends State<_AdminSearch> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      SizedBox(
        width: 340,
        child: TextField(
          controller: controller,
          onChanged: widget.changed,
          onSubmitted: widget.changed,
          decoration: InputDecoration(
            fillColor: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xff263241)
                : Colors.white,
            hintText: widget.hint,
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xffdddde3)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xffdddde3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: adminBlue),
            ),
          ),
        ),
      ),
    ],
  );
}

Widget adminCreateButton(String label, VoidCallback action) =>
    IconButton.filled(
      tooltip: label,
      onPressed: action,
      style: IconButton.styleFrom(
        backgroundColor: adminBlue,
        foregroundColor: Colors.white,
        minimumSize: const Size(48, 48),
      ),
      icon: const Icon(Icons.add),
    );

class Dashboard extends StatefulWidget {
  const Dashboard({
    super.key,
    required this.api,
    required this.logout,
    this.now,
  });
  final Api api;
  final Future<void> Function() logout;
  final DateTime? now;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  late Future<List<List<RowData>>> data;
  int reuseVersion = 0;
  int? selectedYear;
  AnalyticsPeriod transactionPeriod = AnalyticsPeriod.year;
  AnalyticsPeriod categoryPeriod = AnalyticsPeriod.year;
  @override
  void initState() {
    super.initState();
    data = load();
  }

  Future<List<List<RowData>>> load() => Future.wait([
    widget.api.rows('/admin/users'),
    widget.api.rows('/listings?view=admin'),
    widget.api.rows('/requests?admin=true'),
  ]);
  void refresh() => setState(() {
    data = load();
    reuseVersion++;
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(32, 30, 32, 8),
        child: adminPageHeader('Dashboard', refresh),
      ),
      Expanded(
        child: AsyncBody(
          future: data,
          onRetry: refresh,
          builder: (results) {
            final [users, listings, requests] = results;
            final now = widget.now ?? DateTime.now();
            final years = <int>{now.year};
            for (final row in requests) {
              final date = analyticsDate(row);
              if (date != null) years.add(date.year);
            }
            final availableYears = years.toList()
              ..sort((a, b) => b.compareTo(a));
            final year = selectedYear != null && years.contains(selectedYear)
                ? selectedYear!
                : now.year;
            final transactionWindow = AnalyticsWindow.forPeriod(
              transactionPeriod,
              now,
              year,
            );
            final categoryWindow = AnalyticsWindow.forPeriod(
              categoryPeriod,
              now,
              year,
            );
            final periodCounts = List<int>.filled(
              transactionWindow.labels.length,
              0,
            );
            final categoryCounts = <String, int>{};
            for (final row in requests) {
              final date = analyticsDate(row);
              if (date == null) continue;
              if (transactionWindow.contains(date)) {
                periodCounts[transactionWindow.bucket(date)]++;
              }
              if (categoryWindow.contains(date)) {
                final rawCategory = value(row, 'category').trim();
                final category = rawCategory.isEmpty
                    ? 'Uncategorized'
                    : rawCategory;
                categoryCounts[category] = (categoryCounts[category] ?? 0) + 1;
              }
            }
            final metrics = [
              (
                'Users',
                users.where((u) => u['role'] == 'STUDENT').length,
                Icons.groups_rounded,
                adminNavy,
              ),
              (
                'Active listings',
                listings.where((r) => r['status'] == 'Available').length,
                Icons.inventory_2_rounded,
                adminBlue,
              ),
              (
                'Transactions',
                requests.length,
                Icons.receipt_long_rounded,
                const Color(0xff5aa7e3),
              ),
              (
                'Reported listings',
                listings.where((r) => r['reported'] == true).length,
                Icons.flag_outlined,
                adminOrange,
              ),
            ];
            return LayoutBuilder(
              builder: (context, constraints) => ListView(
                key: const ValueKey('dashboard-scroll'),
                padding: const EdgeInsets.fromLTRB(32, 12, 32, 32),
                children: [
                  const Text(
                    'Marketplace overview',
                    style: TextStyle(color: muted, fontSize: 15),
                  ),
                  const SizedBox(height: 16),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: constraints.maxWidth >= 950 ? 4 : 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    mainAxisExtent: 135,
                    children: [
                      for (final (label, count, icon, color) in metrics)
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      label,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Icon(icon, color: Colors.white70, size: 21),
                                ],
                              ),
                              const Spacer(),
                              Text(
                                '$count',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  ReuseStatisticsCard(
                    key: ValueKey('admin-reuse-$reuseVersion'),
                    api: widget.api,
                    admin: true,
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Purchase request analytics',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (transactionPeriod == AnalyticsPeriod.year ||
                          categoryPeriod == AnalyticsPeriod.year) ...[
                        const Text(
                          'Year',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                        const SizedBox(width: 8),
                        _AnalyticsYearMenu(
                          year: year,
                          years: availableYears,
                          onChanged: (value) =>
                              setState(() => selectedYear = value),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Based on request date · All statuses',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, chartConstraints) {
                      final monthlyChart = MonthlyTransactionsChart(
                        counts: periodCounts,
                        labels: transactionWindow.labels,
                        period: transactionPeriod,
                        periodLabel: transactionWindow.description,
                        onPeriodChanged: (value) =>
                            setState(() => transactionPeriod = value),
                      );
                      final categoryChart = CategoryOrdersChart(
                        counts: categoryCounts,
                        stackLegend: chartConstraints.maxWidth < 404,
                        period: categoryPeriod,
                        periodLabel: categoryWindow.description,
                        onPeriodChanged: (value) =>
                            setState(() => categoryPeriod = value),
                      );
                      if (chartConstraints.maxWidth < 950) {
                        return Column(
                          children: [
                            monthlyChart,
                            const SizedBox(height: 14),
                            categoryChart,
                          ],
                        );
                      }
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: monthlyChart),
                            const SizedBox(width: 14),
                            Expanded(child: categoryChart),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xff1b2634)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Transaction overview',
                          style: TextStyle(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? Colors.white
                                : adminNavy,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Current status of purchase requests',
                          style: TextStyle(color: muted),
                        ),
                        const SizedBox(height: 20),
                        for (final (status, color) in [
                          ('Pending', adminOrange),
                          ('Approved', adminBlue),
                          ('Completed', const Color(0xff3c9c80)),
                          ('Rejected', const Color(0xff91a3b3)),
                        ]) ...[
                          Row(
                            children: [
                              Expanded(child: Text(status)),
                              Text(
                                '${requests.where((r) => r['status'] == status).length}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.white
                                      : adminNavy,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              minHeight: 7,
                              value: requests.isEmpty
                                  ? 0
                                  : requests
                                            .where((r) => r['status'] == status)
                                            .length /
                                        requests.length,
                              backgroundColor: const Color(0xffedf2f6),
                              color: color,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ],
  );
}

enum AnalyticsPeriod { day, week, month, year }

DateTime? analyticsDate(RowData row) =>
    DateTime.tryParse(value(row, 'created_at'))?.toLocal();

class AnalyticsWindow {
  const AnalyticsWindow(
    this.period,
    this.start,
    this.end,
    this.labels,
    this.description,
  );
  final AnalyticsPeriod period;
  final DateTime start;
  final DateTime end;
  final List<String> labels;
  final String description;

  factory AnalyticsWindow.forPeriod(
    AnalyticsPeriod period,
    DateTime now,
    int year,
  ) {
    final today = DateTime(now.year, now.month, now.day);
    switch (period) {
      case AnalyticsPeriod.day:
        return AnalyticsWindow(
          period,
          today,
          DateTime(now.year, now.month, now.day + 1),
          [for (var h = 0; h < 24; h++) '${h.toString().padLeft(2, '0')}:00'],
          'today',
        );
      case AnalyticsPeriod.week:
        final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
        return AnalyticsWindow(
          period,
          monday,
          DateTime(monday.year, monday.month, monday.day + 7),
          const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
          'this week',
        );
      case AnalyticsPeriod.month:
        final start = DateTime(now.year, now.month, 1);
        final end = DateTime(now.year, now.month + 1, 1);
        final days = DateTime(now.year, now.month + 1, 0).day;
        return AnalyticsWindow(period, start, end, [
          for (var d = 1; d <= days; d++) '$d',
        ], 'this month');
      case AnalyticsPeriod.year:
        return AnalyticsWindow(
          period,
          DateTime(year),
          DateTime(year + 1),
          MonthlyTransactionsChart.months,
          'in $year',
        );
    }
  }
  bool contains(DateTime date) => !date.isBefore(start) && date.isBefore(end);
  int bucket(DateTime date) => switch (period) {
    AnalyticsPeriod.day => date.hour,
    AnalyticsPeriod.week => date.weekday - 1,
    AnalyticsPeriod.month => date.day - 1,
    AnalyticsPeriod.year => date.month - 1,
  };
}

class _AnalyticsPeriodMenu extends StatelessWidget {
  const _AnalyticsPeriodMenu({
    required this.period,
    required this.onChanged,
    required this.menuKey,
  });
  final AnalyticsPeriod period;
  final ValueChanged<AnalyticsPeriod> onChanged;
  final Key menuKey;
  @override
  Widget build(BuildContext context) => _AnalyticsMenu<AnalyticsPeriod>(
    menuKey: menuKey,
    selected: period,
    values: AnalyticsPeriod.values,
    label: (value) =>
        '${value.name[0].toUpperCase()}${value.name.substring(1)}',
    onChanged: onChanged,
  );
}

class _AnalyticsYearMenu extends StatelessWidget {
  const _AnalyticsYearMenu({
    required this.year,
    required this.years,
    required this.onChanged,
  });
  final int year;
  final List<int> years;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => _AnalyticsMenu<int>(
    menuKey: const ValueKey('dashboard-analytics-year'),
    selected: year,
    values: years,
    label: (value) => '$value',
    onChanged: onChanged,
  );
}

class _AnalyticsMenu<T> extends StatelessWidget {
  const _AnalyticsMenu({
    required this.menuKey,
    required this.selected,
    required this.values,
    required this.label,
    required this.onChanged,
  });
  final Key menuKey;
  final T selected;
  final List<T> values;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return PopupMenuButton<T>(
      key: menuKey,
      tooltip: 'Choose period',
      onSelected: onChanged,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: dark ? const Color(0xff405369) : const Color(0xffe0e7ee),
        ),
      ),
      itemBuilder: (_) => [
        for (final option in values)
          PopupMenuItem<T>(
            value: option,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Expanded(
                  child: Text(
                    label(option),
                    style: TextStyle(
                      color: option == selected
                          ? (dark ? const Color(0xff8ecbfa) : adminBlue)
                          : null,
                      fontWeight: option == selected
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                if (option == selected)
                  Icon(
                    Icons.check_rounded,
                    size: 17,
                    color: dark ? const Color(0xff8ecbfa) : adminBlue,
                  )
                else
                  const SizedBox(width: 17),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: dark ? const Color(0xff263545) : const Color(0xfffafbfd),
          border: Border.all(
            color: dark ? const Color(0xff4b6075) : const Color(0xffdce3eb),
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label(selected),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: dark ? const Color(0xffd7e6f4) : adminNavy,
              ),
            ),
            const SizedBox(width: 5),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 17,
              color: dark ? const Color(0xffd7e6f4) : adminNavy,
            ),
          ],
        ),
      ),
    );
  }
}

class MonthlyTransactionsChart extends StatelessWidget {
  const MonthlyTransactionsChart({
    super.key,
    required this.counts,
    required this.labels,
    required this.period,
    required this.periodLabel,
    required this.onPeriodChanged,
  });
  final List<int> counts;
  final List<String> labels;
  final AnalyticsPeriod period;
  final String periodLabel;
  final ValueChanged<AnalyticsPeriod> onPeriodChanged;
  static const months = [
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

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final total = counts.fold<int>(0, (sum, count) => sum + count);
    final highest = counts.fold<int>(
      0,
      (maximum, count) => math.max(maximum, count),
    );
    return _DashboardChartCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  switch (period) {
                    AnalyticsPeriod.day => 'Transactions by Hour',
                    AnalyticsPeriod.week ||
                    AnalyticsPeriod.month => 'Transactions by Day',
                    AnalyticsPeriod.year => 'Transactions by Month',
                  },
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _AnalyticsPeriodMenu(
                period: period,
                onChanged: onPeriodChanged,
                menuKey: const ValueKey('transaction-period'),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '$total ${total == 1 ? 'request' : 'requests'} $periodLabel',
            style: const TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 168,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 28,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${math.max(highest, 1)}',
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                      const Text(
                        '0',
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Semantics(
                    label: [
                      for (var i = 0; i < labels.length; i++)
                        '${labels[i]}: ${counts[i]} requests',
                    ].join(', '),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: _MonthlyChartPainter(
                            counts: counts,
                            dark: dark,
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < labels.length; i++)
                              Expanded(
                                child: Tooltip(
                                  message:
                                      '${labels[i]}: ${counts[i]} requests',
                                  child: const SizedBox.expand(),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(width: 28),
              for (var i = 0; i < labels.length; i++)
                if (labels.length <= 12 ||
                    i % ((labels.length / 6).ceil()) == 0)
                  Expanded(
                    child: Text(
                      labels[i],
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: muted, fontSize: 9),
                    ),
                  ),
            ],
          ),
          if (total == 0)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'No requests for this period.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

class _MonthlyChartPainter extends CustomPainter {
  _MonthlyChartPainter({required this.counts, required this.dark});
  final List<int> counts;
  final bool dark;
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = dark ? const Color(0xff344456) : const Color(0xffe9eef3)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = 5 + (size.height - 10) * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final maxCount = math.max(1, counts.reduce(math.max));
    final points = [
      for (var i = 0; i < counts.length; i++)
        Offset(
          size.width * (i + .5) / counts.length,
          5 + (size.height - 10) * (1 - counts[i] / maxCount),
        ),
    ];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    final fill = Path.from(line)
      ..lineTo(points.last.dx, size.height - 5)
      ..lineTo(points.first.dx, size.height - 5)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            adminBlue.withValues(alpha: .22),
            adminBlue.withValues(alpha: .02),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = adminBlue
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < points.length; i++) {
      if (counts[i] > 0)
        canvas.drawCircle(points[i], 3, Paint()..color = adminBlue);
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyChartPainter oldDelegate) =>
      !listEquals(oldDelegate.counts, counts) || oldDelegate.dark != dark;
}

class CategoryOrdersChart extends StatelessWidget {
  const CategoryOrdersChart({
    super.key,
    required this.counts,
    this.stackLegend = false,
    required this.period,
    required this.periodLabel,
    required this.onPeriodChanged,
  });
  final Map<String, int> counts;
  final bool stackLegend;
  final AnalyticsPeriod period;
  final String periodLabel;
  final ValueChanged<AnalyticsPeriod> onPeriodChanged;
  static const colors = [
    Color(0xff3489c7),
    Color(0xff60b2e4),
    Color(0xffffbc3a),
    Color(0xfff08952),
    Color(0xff7167d9),
    Color(0xff7f99a9),
  ];

  @override
  Widget build(BuildContext context) {
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final n = b.value.compareTo(a.value);
        return n != 0 ? n : a.key.compareTo(b.key);
      });
    final visible = sorted
        .take(5)
        .map((entry) => MapEntry(entry.key, entry.value))
        .toList();
    if (sorted.length > 5)
      visible.add(
        MapEntry(
          'Other categories',
          sorted.skip(5).fold<int>(0, (sum, entry) => sum + entry.value),
        ),
      );
    final total = sorted.fold<int>(0, (sum, entry) => sum + entry.value);
    return _DashboardChartCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Text(
                  'Most Ordered Categories',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              _AnalyticsPeriodMenu(
                period: period,
                onChanged: onPeriodChanged,
                menuKey: const ValueKey('category-period'),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Share of purchase requests $periodLabel',
            style: const TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 18),
          if (total == 0)
            const SizedBox(
              height: 180,
              child: Center(
                child: Text(
                  'No category data for this period.',
                  style: TextStyle(color: muted),
                ),
              ),
            )
          else
            Builder(
              builder: (context) {
                final ring = SizedBox(
                  width: 158,
                  height: 158,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: Semantics(
                          label: 'Total $total requests',
                          child: CustomPaint(
                            painter: _CategoryChartPainter(
                              values: visible
                                  .map((entry) => entry.value)
                                  .toList(),
                              colors: colors,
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
                            'requests',
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
                final legend = Column(
                  children: [
                    for (var i = 0; i < visible.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: colors[i],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                visible[i].key,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${visible[i].value} · ${(visible[i].value * 100 / total).toStringAsFixed(0)}%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
                return stackLegend
                    ? Column(
                        children: [ring, const SizedBox(height: 16), legend],
                      )
                    : Row(
                        children: [
                          ring,
                          const SizedBox(width: 22),
                          Expanded(child: legend),
                        ],
                      );
              },
            ),
        ],
      ),
    );
  }
}

class _CategoryChartPainter extends CustomPainter {
  _CategoryChartPainter({required this.values, required this.colors});
  final List<int> values;
  final List<Color> colors;
  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<int>(0, (sum, value) => sum + value);
    if (total == 0) return;
    final rect = (Offset.zero & size).deflate(14);
    var angle = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = 2 * math.pi * values[i] / total;
      canvas.drawArc(
        rect,
        angle,
        sweep,
        false,
        Paint()
          ..color = colors[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 27,
      );
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryChartPainter oldDelegate) =>
      !listEquals(oldDelegate.values, values);
}

class _DashboardChartCard extends StatelessWidget {
  const _DashboardChartCard({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xff1b2634)
          : Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: child,
  );
}

class Moderation extends StatefulWidget {
  const Moderation({
    super.key,
    required this.api,
    required this.users,
    this.forceDesktop = false,
  });
  final Api api;
  final bool users;
  final bool forceDesktop;
  @override
  State<Moderation> createState() => _ModerationState();
}

class _ModerationState extends State<Moderation> {
  late Future<List<RowData>> data;
  String query = '';
  String filter = 'All';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    data = load();
  }

  @override
  void didUpdateWidget(covariant Moderation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.users != widget.users) {
      query = '';
      filter = 'All';
      data = load();
    }
  }

  Future<List<RowData>> load() =>
      widget.api.rows(widget.users ? '/admin/users' : '/listings?view=admin');

  bool matchesStatus(RowData row, String mode) {
    if (widget.users) {
      final suspended = row['suspended'] == true;
      final verified = row['verified'] == true;
      return switch (mode) {
        'Verified' => verified && !suspended,
        'Unverified' => !verified && !suspended,
        'Suspended' => suspended,
        _ => true,
      };
    }
    return switch (mode) {
      'Active' => row['status'] == 'Available',
      'Reported' => row['reported'] == true,
      'Removed' => row['status'] == 'Removed',
      _ => true,
    };
  }

  Widget statusFilters({required bool desktop}) => FutureBuilder<List<RowData>>(
    future: data,
    builder: (context, snapshot) {
      final matching =
          snapshot.connectionState == ConnectionState.done && !snapshot.hasError
          ? snapshot.data?.where((row) {
              if (widget.users && row['role'] != 'STUDENT') return false;
              final text = widget.users
                  ? "${row['id']} ${row['name']} ${row['email']}"
                  : desktop
                  ? "${row['id']} ${row['title']} ${row['category']} ${row['seller_name']}"
                  : "${row['title']} ${row['seller_name']}";
              return text.toLowerCase().contains(query);
            }).toList()
          : null;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final mode
              in widget.users
                  ? ['All', 'Verified', 'Unverified', 'Suspended']
                  : ['All', 'Active', 'Reported', 'Removed'])
            ChoiceChip(
              label: Text(
                matching == null
                    ? mode
                    : '$mode (${matching.where((row) => matchesStatus(row, mode)).length})',
              ),
              selected: filter == mode,
              onSelected: (_) => setState(() => filter = mode),
            ),
        ],
      );
    },
  );
  void refresh() => setState(() {
    data = load();
  });

  Future<void> editUser([RowData? row]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => UserEditorDialog(api: widget.api, user: row),
    );
    if (saved == true && mounted) {
      notice(context, 'User saved.');
      refresh();
    }
  }

  Future<void> restoreListing(RowData row) async {
    if (busy) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => ListingModerationReasonDialog(
        restore: true,
        title: value(row, 'title'),
      ),
    );
    if (reason == null) return;
    if (!mounted) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/admin/listings/${row['id']}/restore', {
        'reason': reason,
      });
      if (mounted) {
        notice(context, 'Listing restored.');
        refresh();
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> viewListingReports(RowData row) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => ListingReportsDialog(api: widget.api, listing: row),
    );
    if (changed == true && mounted) refresh();
  }

  Future<bool> remove(RowData row) async {
    if (busy) return false;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => ListingModerationReasonDialog(
        restore: false,
        title: value(row, 'title'),
      ),
    );
    if (reason == null || !mounted) return false;
    setState(() {
      busy = true;
    });
    try {
      await widget.api.call(
        '/listings/${row['id']}',
        method: 'DELETE',
        data: {'reason': reason},
      );
      if (mounted) {
        notice(context, 'Listing removed.');
        refresh();
      }
      return true;
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
      return false;
    } finally {
      if (mounted)
        setState(() {
          busy = false;
        });
    }
  }

  Future<void> verifyUser(RowData row) async {
    if (busy) return;
    if (!await confirm(
      context,
      'Mark user as verified?',
      'Confirm the campus email belongs to this user. They can sign in without an email verification code.',
    )) {
      return;
    }
    if (!mounted) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/admin/users/${row['id']}/verify');
      if (mounted) {
        notice(context, 'User marked as verified.');
        refresh();
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> suspend(RowData row) async {
    if (busy) return;
    final suspended = row['suspended'] == true;
    String? reason;
    if (suspended) {
      if (!await confirm(
        context,
        'Restore account?',
        'The student can sign in again.',
      ))
        return;
    } else {
      reason = await showDialog<String>(
        context: context,
        builder: (_) => const AccountSuspensionReasonDialog(),
      );
      if (reason == null) return;
    }
    if (!mounted) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/admin/users/${row['id']}', {
        'suspended': !suspended,
        if (reason != null) 'reason': reason,
      });
      if (mounted) {
        notice(
          context,
          suspended
              ? 'Account restored.'
              : 'Account suspended. The student has been emailed.',
        );
        refresh();
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.forceDesktop || MediaQuery.sizeOf(context).width >= 1000
      ? desktop()
      : Column(
          children: [
            sectionHeader(
              widget.users ? 'User Management' : 'Listing Monitoring',
              widget.users ? Icons.groups : Icons.inventory_2,
              adminBlue,
              refresh,
            ),
            if (widget.users)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: PrimaryButton(
                  'Create User',
                  () => editUser(),
                  icon: Icons.person_add,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 13, 20, 0),
              child: TextField(
                decoration: InputDecoration(
                  fillColor: Colors.white,
                  prefixIcon: const Icon(Icons.search),
                  hintText: widget.users
                      ? 'Search name or email'
                      : 'Search listing or seller',
                ),
                onChanged: (text) =>
                    setState(() => query = text.toLowerCase().trim()),
              ),
            ),
            if (!widget.users) statusFilters(desktop: false),
            Expanded(
              child: AsyncBody(
                future: data,
                onRetry: refresh,
                builder: (rows) {
                  final matches = rows.where((row) {
                    if (widget.users && row['role'] != 'STUDENT') return false;
                    final text = widget.users
                        ? "${row['name']} ${row['email']}"
                        : "${row['title']} ${row['seller_name']}";
                    if (!text.toLowerCase().contains(query)) return false;
                    return matchesStatus(row, filter);
                  }).toList();
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (matches.isEmpty) const Empty('No results found.'),
                      for (final row in matches)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Panel(
                            child: widget.users
                                ? userCard(row)
                                : listingCard(row),
                          ),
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
        adminPageHeader(
          widget.users ? 'User Management' : 'Listing Monitoring',
          refresh,
        ),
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
                widget.users
                    ? 'Search ID, name or email'
                    : 'Search ID, listing, category or seller',
                (text) => setState(() => query = text.toLowerCase().trim()),
              ),
              if (widget.users)
                adminCreateButton('Create User', () => editUser()),
            ],
          ),
        ),
        ...[
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: statusFilters(desktop: true)),
        ],
        const SizedBox(height: 24),
        Expanded(
          child: AsyncBody(
            future: data,
            onRetry: refresh,
            builder: (rows) {
              final visible = rows.where((row) {
                if (widget.users && row['role'] != 'STUDENT') return false;
                final text = widget.users
                    ? "${row['id']} ${row['name']} ${row['email']}"
                    : "${row['id']} ${row['title']} ${row['category']} ${row['seller_name']}";
                if (!text.toLowerCase().contains(query)) return false;
                return matchesStatus(row, filter);
              }).toList();
              return AdminTable(
                columns: widget.users
                    ? [
                        'ID',
                        'EMAIL',
                        'USERNAME',
                        'CREATED DATE',
                        'LAST LOGIN',
                        'STATUS',
                        'ACTION',
                      ]
                    : [
                        'ID',
                        'PHOTO',
                        'ITEM',
                        'CATEGORY',
                        'SELLER',
                        'PRICE',
                        'DATE CREATED',
                        'STATUS',
                        'ACTIONS',
                      ],
                rows: [
                  for (final row in visible)
                    widget.users ? desktopUserRow(row) : desktopListingRow(row),
                ],
                sortKeys: [
                  for (final row in visible)
                    widget.users
                        ? [
                            row['id'],
                            row['email'],
                            row['name'],
                            row['created_at'],
                            row['last_login_at'],
                            row['suspended'] == true
                                ? 'Suspended'
                                : row['verified'] == true
                                ? 'Verified'
                                : 'Unverified',
                            null,
                          ]
                        : [
                            row['id'],
                            null,
                            row['title'],
                            row['category'],
                            row['seller_name'],
                            num.tryParse('${row['price']}'),
                            row['created_at'],
                            row['reported'] == true &&
                                    row['status'] != 'Removed'
                                ? 'Reported'
                                : row['status'],
                            null,
                          ],
                ],
              );
            },
          ),
        ),
      ],
    ),
  );

  DataRow desktopUserRow(RowData row) {
    final suspended = row['suspended'] == true;
    final verified = row['verified'] == true;
    return DataRow(
      cells: [
        DataCell(adminCell(value(row, 'id'))),
        DataCell(adminCell(value(row, 'email'))),
        DataCell(adminCell(value(row, 'name'))),
        DataCell(adminCell(adminDate(row['created_at']))),
        DataCell(adminCell(adminDate(row['last_login_at']))),
        DataCell(
          Pill(
            suspended
                ? 'Suspended'
                : verified
                ? 'Verified'
                : 'Unverified',
            color: suspended
                ? adminBlue
                : verified
                ? green
                : muted,
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              adminAction(
                'View user',
                Icons.visibility_outlined,
                busy ? null : () => editUser(row),
              ),
              if (!verified)
                adminAction(
                  'Mark as Verified',
                  Icons.verified_user_outlined,
                  busy ? null : () => verifyUser(row),
                ),
              adminAction(
                suspended ? 'Restore user' : 'Suspend user',
                suspended ? Icons.lock_open : Icons.block,
                busy ? null : () => suspend(row),
              ),
            ],
          ),
        ),
      ],
    );
  }

  DataRow desktopListingRow(RowData row) {
    final status = row['reported'] == true && row['status'] != 'Removed'
        ? 'Reported'
        : row['status'] == 'Removed'
        ? removalLabel(row)
        : value(row, 'status');
    return DataRow(
      cells: [
        DataCell(adminCell(value(row, 'id'))),
        DataCell(
          SizedBox.square(
            dimension: 38,
            child: ItemPhoto(row, radius: 6, fit: BoxFit.contain),
          ),
        ),
        DataCell(adminCell(value(row, 'title'))),
        DataCell(adminCell(value(row, 'category'))),
        DataCell(adminCell(value(row, 'seller_name'))),
        DataCell(adminCell(rm(row['price']))),
        DataCell(adminCell(adminDate(row['created_at']))),
        DataCell(Pill(status, color: adminBlue)),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              adminAction(
                'View listing',
                Icons.visibility_outlined,
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => ItemDetails(
                      api: widget.api,
                      item: row,
                      admin: true,
                      remove: remove,
                    ),
                  ),
                ),
              ),
              adminAction(
                'View reports',
                Icons.flag_outlined,
                () => viewListingReports(row),
              ),
              if (row['status'] != 'Removed')
                adminAction(
                  'Remove listing',
                  Icons.block_outlined,
                  busy ? null : () => remove(row),
                  danger: true,
                ),
              if (row['status'] == 'Removed' && row['removed_by'] == 'Admin')
                adminAction(
                  'Restore listing',
                  Icons.restore,
                  busy ? null : () => restoreListing(row),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget userCard(RowData row) {
    final suspended = row['suspended'] == true;
    final verified = row['verified'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: const Color(0xffeaf2f9),
            child: Heading(
              initials(value(row, 'name')),
              color: adminBlue,
              size: 16,
            ),
          ),
          title: Heading(value(row, 'name'), size: 16),
          subtitle: Text("ID: ${row['id']} · ${value(row, 'email')}"),
        ),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Pill(
                  suspended
                      ? 'Suspended'
                      : verified
                      ? 'Verified'
                      : 'Unverified',
                  color: suspended
                      ? adminBlue
                      : verified
                      ? green
                      : muted,
                ),
              ),
            ),
            if (row['role'] == 'STUDENT') ...[
              IconButton(
                tooltip: 'View student',
                visualDensity: VisualDensity.compact,
                onPressed: () => editUser(row),
                icon: const Icon(Icons.visibility_outlined),
              ),
              SizedBox(
                width: 88,
                child: TextButton(
                  onPressed: busy ? null : () => suspend(row),
                  child: Text(suspended ? 'Restore' : 'Suspend'),
                ),
              ),
            ],
          ],
        ),
        if (!verified && row['role'] == 'STUDENT')
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: busy ? null : () => verifyUser(row),
              icon: const Icon(Icons.verified_user_outlined, size: 18),
              label: const Text('Mark as Verified'),
            ),
          ),
      ],
    );
  }

  Widget listingCard(RowData row) => Column(
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () => viewListingReports(row),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('View reports'),
        ),
      ),
      if (row['status'] == 'Removed' && row['removed_by'] == 'Admin')
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: busy ? null : () => restoreListing(row),
            icon: const Icon(Icons.restore),
            label: const Text('Restore'),
          ),
        ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: SizedBox.square(
          dimension: 49,
          child: ItemPhoto(row, radius: 10),
        ),
        title: Heading(value(row, 'title'), size: 16),
        subtitle: Text(
          "ID: ${row['id']} · ${value(row, 'category')} · ${row['seller_name']} · ${rm(row['price'])}\nDate created: ${adminDate(row['created_at'])}",
        ),
        trailing: Pill(
          row['reported'] == true && row['status'] != 'Removed'
              ? 'Reported'
              : row['status'] == 'Removed'
              ? removalLabel(row)
              : value(row, 'status'),
          color: adminBlue,
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ItemDetails(
              api: widget.api,
              item: row,
              admin: true,
              remove: remove,
            ),
          ),
        ),
      ),
    ],
  );
}

class ListingReportsDialog extends StatefulWidget {
  const ListingReportsDialog({
    super.key,
    required this.api,
    required this.listing,
  });
  final Api api;
  final RowData listing;
  @override
  State<ListingReportsDialog> createState() => _ListingReportsDialogState();
}

class _ListingReportsDialogState extends State<ListingReportsDialog> {
  late Future<List<RowData>> reports;
  bool changed = false, busy = false;
  @override
  void initState() {
    super.initState();
    reports = load();
  }

  Future<List<RowData>> load() =>
      widget.api.rows('/admin/listings/${widget.listing['id']}/reports');
  Future<void> review(RowData report, String status) async {
    if (busy) return;
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _ReportReviewNoteDialog(status: status),
    );
    if (note == null || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/admin/reports/${report['id']}', {
        'status': status,
        'note': note,
      });
      if (mounted)
        setState(() {
          changed = true;
          reports = load();
        });
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) Navigator.pop(context, changed);
    },
    child: AlertDialog(
      title: Text('Reports · ${value(widget.listing, 'title')}'),
      content: SizedBox(
        width: 520,
        child: FutureBuilder<List<RowData>>(
          future: reports,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load reports.'),
                  TextButton(
                    onPressed: () => setState(() {
                      reports = load();
                    }),
                    child: const Text('Retry'),
                  ),
                ],
              );
            if (!snapshot.hasData)
              return const SizedBox(
                height: 60,
                child: Center(child: CircularProgressIndicator()),
              );
            final rows = snapshot.data!;
            if (rows.isEmpty) return const Text('No reports for this listing.');
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final row in rows) ...[
                    Text(
                      '${value(row, 'status')} · ${value(row, 'reporter_name').isEmpty ? 'Earlier report' : value(row, 'reporter_name')}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(value(row, 'reason')),
                    if (value(row, 'review_note').isNotEmpty)
                      Text('Review note: ${value(row, 'review_note')}'),
                    if (row['status'] != 'Pending')
                      Text(
                        'Reviewed by ${value(row, 'reviewer_name').isEmpty ? 'Administrator' : value(row, 'reviewer_name')} · ${adminDate(row['reviewed_at'])}',
                        style: const TextStyle(color: muted, fontSize: 12),
                      ),
                    Text(
                      adminDate(row['created_at']),
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    if (row['status'] == 'Pending')
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => review(row, 'Resolved'),
                            child: const Text('Mark resolved'),
                          ),
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => review(row, 'Dismissed'),
                            child: const Text('Dismiss report'),
                          ),
                        ],
                      ),
                    const Divider(),
                  ],
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, changed),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class _ReportReviewNoteDialog extends StatefulWidget {
  const _ReportReviewNoteDialog({required this.status});
  final String status;
  @override
  State<_ReportReviewNoteDialog> createState() =>
      _ReportReviewNoteDialogState();
}

class _ReportReviewNoteDialogState extends State<_ReportReviewNoteDialog> {
  final note = TextEditingController();
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.status == 'Resolved' ? 'Mark report resolved?' : 'Dismiss report?',
    ),
    content: TextField(
      controller: note,
      maxLength: 200,
      minLines: 2,
      maxLines: 4,
      decoration: const InputDecoration(labelText: 'Review note (optional)'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, note.text.trim()),
        child: const Text('Confirm'),
      ),
    ],
  );
}

class SuggestedReasons extends StatelessWidget {
  const SuggestedReasons({
    super.key,
    required this.controller,
    required this.options,
  });
  final TextEditingController controller;
  final List<String> options;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Suggested reasons',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final option in options)
            ActionChip(
              label: Text(option),
              onPressed: () {
                controller.text = option;
                controller.selection = TextSelection.collapsed(
                  offset: option.length,
                );
              },
            ),
        ],
      ),
    ],
  );
}

class ExchangeStopReasonDialog extends StatefulWidget {
  const ExchangeStopReasonDialog({super.key, required this.matched});
  final bool matched;
  @override
  State<ExchangeStopReasonDialog> createState() =>
      _ExchangeStopReasonDialogState();
}

class _ExchangeStopReasonDialogState extends State<ExchangeStopReasonDialog> {
  final reason = TextEditingController();
  bool showError = false;
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.matched ? 'Cancel this exchange?' : 'Stop waiting?'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.matched
                  ? 'Both students will be notified of the reason. The exchange record will be kept.'
                  : 'The owner will be notified of the reason and the item will leave the matching queue.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reason,
              maxLength: 200,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Reason for stopping',
                errorText: showError ? 'Please enter a reason.' : null,
              ),
            ),
            SuggestedReasons(
              controller: reason,
              options: const [
                'Prohibited item',
                'Misleading item information',
                'Safety concern',
                'Reported policy violation',
              ],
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
            setState(() => showError = true);
            return;
          }
          Navigator.pop(context, text);
        },
        child: const Text('Confirm'),
      ),
    ],
  );
}

class AccountSuspensionReasonDialog extends StatefulWidget {
  const AccountSuspensionReasonDialog({super.key});
  @override
  State<AccountSuspensionReasonDialog> createState() =>
      _AccountSuspensionReasonDialogState();
}

class _AccountSuspensionReasonDialogState
    extends State<AccountSuspensionReasonDialog> {
  final reason = TextEditingController();
  bool showError = false;
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Suspend account?'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The student will lose marketplace access and receive an email explaining why. Stop their active transactions and exchanges first so the other users are notified.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reason,
              maxLength: 200,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Reason for suspension',
                errorText: showError ? 'Please enter a reason.' : null,
              ),
            ),
            SuggestedReasons(
              controller: reason,
              options: const [
                'Repeated policy violations',
                'Fraudulent activity',
                'Harassment or abusive behavior',
              ],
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
            setState(() => showError = true);
            return;
          }
          Navigator.pop(context, text);
        },
        child: const Text('Suspend Account'),
      ),
    ],
  );
}

class ListingModerationReasonDialog extends StatefulWidget {
  const ListingModerationReasonDialog({
    super.key,
    required this.restore,
    required this.title,
    this.exchange = false,
  });
  final bool restore;
  final bool exchange;
  final String title;
  @override
  State<ListingModerationReasonDialog> createState() =>
      _ListingModerationReasonDialogState();
}

class _ListingModerationReasonDialogState
    extends State<ListingModerationReasonDialog> {
  final reason = TextEditingController();
  String? error;
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.restore ? 'Restore' : 'Remove';
    return AlertDialog(
      title: Text('$action ${widget.exchange ? 'exchange item' : 'listing'}?'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.exchange
                    ? 'The owner will be notified why “${widget.title}” was ${widget.restore ? 'restored' : 'removed'}.'
                    : widget.restore
                    ? 'The seller will be notified why “${widget.title}” was restored. Previously rejected requests remain rejected.'
                    : 'The seller will be notified why “${widget.title}” was removed. Active transactions must be stopped first.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: reason,
                maxLength: 200,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: widget.restore
                      ? 'Reason for restoring'
                      : 'Reason for removing',
                ),
              ),
              if (error != null)
                Text(error!, style: const TextStyle(color: Colors.red)),
              SuggestedReasons(
                controller: reason,
                options: widget.restore
                    ? const [
                        'Issue resolved',
                        'Listing reviewed and approved',
                        'Removal was a mistake',
                      ]
                    : const [
                        'Unreasonable price',
                        'Misleading information',
                        'Prohibited item',
                        'Inappropriate content',
                      ],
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
                error = 'Please enter a reason.';
              });
              return;
            }
            Navigator.pop(context, text);
          },
          child: Text(
            '$action ${widget.exchange ? 'Exchange Item' : 'Listing'}',
          ),
        ),
      ],
    );
  }
}

class UserEditorDialog extends StatefulWidget {
  const UserEditorDialog({super.key, required this.api, this.user});
  final Api api;
  final RowData? user;

  @override
  State<UserEditorDialog> createState() => _UserEditorDialogState();
}

class _UserEditorDialogState extends State<UserEditorDialog> {
  late final TextEditingController name;
  late final TextEditingController email;
  final password = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(
      text: widget.user == null ? '' : value(widget.user!, 'name'),
    );
    email = TextEditingController(
      text: widget.user == null ? '' : value(widget.user!, 'email'),
    );
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    if (name.text.trim().isEmpty || email.text.trim().isEmpty) {
      setState(() => error = 'Enter a name and campus email.');
      return;
    }
    if (widget.user == null && password.text.length < 8) {
      setState(() => error = 'Use at least 8 characters for your password.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.call(
        widget.user == null
            ? '/admin/users'
            : '/admin/users/${widget.user!['id']}',
        method: widget.user == null ? 'POST' : 'PUT',
        data: {
          'name': name.text.trim(),
          if (widget.user == null) 'email': email.text.trim(),
          if (widget.user == null) 'password': password.text,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.user == null ? 'Create user' : 'User details'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: name,
            readOnly: widget.user != null,
            decoration: const InputDecoration(hintText: 'Full name'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: email,
            readOnly: widget.user != null,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              hintText: 'Campus email',
              helperText: widget.user == null
                  ? null
                  : 'Campus email cannot be changed by an administrator.',
            ),
          ),
          if (widget.user == null) ...[
            const SizedBox(height: 10),
            input(password, 'Temporary password', secret: true),
          ],
          if (error != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(error!, style: const TextStyle(color: Colors.red)),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            widget.user == null
                ? 'The student will receive a verification code when they sign in for the first time.'
                : 'Only the student can update their username and campus email from their profile.',
            style: const TextStyle(color: muted, fontSize: 13),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: Text(widget.user == null ? 'Cancel' : 'Close'),
      ),
      if (widget.user == null) FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Saving…' : 'Save'),
      ),
    ],
  );
}

bool exchangeFlag(dynamic v) => v == true || (v is num && v != 0);
String removalLabel(RowData row) => switch (row['removed_by']) {
  'Admin' => 'Removed by admin',
  'Owner' => 'Removed by owner',
  _ => 'Removed (unknown origin)',
};
String exchangePoolStatus(RowData row) {
  if (exchangeFlag(row['removed'])) return 'Removed';
  if (exchangeFlag(row['cancelled'])) return 'Cancelled';
  if (exchangeFlag(row['finished'])) return 'Finished';
  if (exchangeFlag(row['awaiting_confirmation']))
    return 'Awaiting confirmation';
  if (row['recipient'] != null) return 'Matched';
  if (exchangeFlag(row['waiting'])) return 'Waiting';
  if (value(row, 'image').isEmpty) return 'No photo';
  return 'Available';
}

class AdminConditionRates extends StatefulWidget {
  const AdminConditionRates({super.key, required this.api});
  final Api api;
  @override
  State<AdminConditionRates> createState() => _AdminConditionRatesState();
}

class _AdminConditionRatesState extends State<AdminConditionRates> {
  late Future<List<RowData>> data;
  @override
  void initState() {
    super.initState();
    data = widget.api.rows('/admin/condition-rates');
  }

  void refresh() => setState(() {
    data = widget.api.rows('/admin/condition-rates');
  });

  Future<void> edit(RowData row) async {
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => _ConditionRateEditor(api: widget.api, row: row),
    );
    if (updated == true && mounted) {
      refresh();
      notice(context, 'Condition rate updated.');
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 32, 32, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        adminPageHeader('Condition Rate Management', refresh),
        const SizedBox(height: 12),
        const Text(
          'Rates are applied after the category rate to calculate the suggested price.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 24),
        Expanded(
          child: AsyncBody<List<RowData>>(
            future: data,
            onRetry: refresh,
            builder: (rows) => AdminTable(
              minWidth: 700,
              columns: const ['CONDITION', 'SUGGESTION RATE', 'ACTIONS'],
              sortKeys: [
                for (final row in rows)
                  [row['name'], row['suggest_percent'], null],
              ],
              rows: [
                for (final row in rows)
                  DataRow(
                    cells: [
                      DataCell(adminCell(value(row, 'name'))),
                      DataCell(adminCell('${value(row, 'suggest_percent')}%')),
                      DataCell(
                        adminAction(
                          'Edit condition rate',
                          Icons.edit_outlined,
                          () => edit(row),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _ConditionRateEditor extends StatefulWidget {
  const _ConditionRateEditor({required this.api, required this.row});
  final Api api;
  final RowData row;
  @override
  State<_ConditionRateEditor> createState() => _ConditionRateEditorState();
}

class _ConditionRateEditorState extends State<_ConditionRateEditor> {
  late final percent = TextEditingController(
    text: value(widget.row, 'suggest_percent'),
  );
  bool busy = false;
  String? error;
  @override
  void dispose() {
    percent.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    final rate = int.tryParse(percent.text.trim());
    if (rate == null || rate < 0 || rate > 100) {
      setState(() {
        error = 'Enter a whole percentage from 0 to 100.';
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.call(
        '/admin/condition-rates',
        method: 'PUT',
        data: {'condition': widget.row['name'], 'suggestPercent': rate},
      );
      if (mounted) Navigator.pop(context, true);
    } catch (ex) {
      if (mounted)
        setState(() {
          error = ex.toString();
        });
    } finally {
      if (mounted)
        setState(() {
          busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit condition rate'),
    content: SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value(widget.row, 'name'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: percent,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Suggestion rate (%)',
              suffixText: '%',
            ),
            onSubmitted: (_) => save(),
          ),
          const SizedBox(height: 10),
          const Text(
            'Suggested price = original price × category rate × condition rate.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: const TextStyle(color: Colors.red)),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Saving…' : 'Save'),
      ),
    ],
  );
}

class AdminCategories extends StatefulWidget {
  const AdminCategories({super.key, required this.api});
  final Api api;
  @override
  State<AdminCategories> createState() => _AdminCategoriesState();
}

class _AdminCategoriesState extends State<AdminCategories> {
  late Future<List<RowData>> data;
  String query = '';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    data = widget.api.rows('/admin/categories');
  }

  void refresh() => setState(() {
    data = widget.api.rows('/admin/categories');
  });

  Future<void> edit([RowData? row]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _CategoryEditor(api: widget.api, category: row),
    );
    if (saved == true && mounted) {
      refresh();
      notice(context, row == null ? 'Category created.' : 'Category updated.');
    }
  }

  Future<void> remove(RowData row) async {
    if (busy ||
        !await confirm(
          context,
          'Delete category?',
          'Delete ${value(row, 'name')}? Categories used by listings or transaction history cannot be deleted.',
        ))
      return;
    if (!mounted) return;
    setState(() {
      busy = true;
    });
    try {
      await widget.api.call('/admin/categories/${row['id']}', method: 'DELETE');
      if (mounted) {
        refresh();
        notice(context, 'Category deleted.');
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted)
        setState(() {
          busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 32, 32, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        adminPageHeader('Category Management', refresh),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            adminSearch(
              'Search category',
              (text) => setState(() {
                query = text.trim().toLowerCase();
              }),
            ),
            adminCreateButton('Create Category', () => edit()),
          ],
        ),
        const SizedBox(height: 24),
        Expanded(
          child: AsyncBody(
            future: data,
            onRetry: refresh,
            builder: (rows) {
              final visible = rows
                  .where(
                    (row) => value(row, 'name').toLowerCase().contains(query),
                  )
                  .toList();
              return AdminTable(
                minWidth: 700,
                columns: const [
                  'ID',
                  'CATEGORY',
                  'SUGGESTION RATE',
                  'LISTINGS',
                  'ACTIONS',
                ],
                sortKeys: [
                  for (final row in visible)
                    [
                      row['id'],
                      row['name'],
                      row['suggest_percent'],
                      row['listing_count'],
                      null,
                    ],
                ],
                rows: [
                  for (final row in visible)
                    DataRow(
                      cells: [
                        DataCell(adminCell(value(row, 'id'))),
                        DataCell(adminCell(value(row, 'name'))),
                        DataCell(
                          adminCell('${value(row, 'suggest_percent')}%'),
                        ),
                        DataCell(adminCell(value(row, 'listing_count'))),
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              adminAction(
                                'Edit category',
                                Icons.edit_outlined,
                                busy ? null : () => edit(row),
                              ),
                              adminAction(
                                'Delete category',
                                Icons.delete_outline,
                                busy ? null : () => remove(row),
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
}

class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({required this.api, this.category});
  final Api api;
  final RowData? category;
  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  late final name = TextEditingController(
    text: widget.category == null ? '' : value(widget.category!, 'name'),
  );
  late final percent = TextEditingController(
    text: widget.category == null
        ? '70'
        : value(widget.category!, 'suggest_percent'),
  );
  bool busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    percent.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    final text = name.text.trim();
    final rate = int.tryParse(percent.text.trim());
    if (text.isEmpty || text.toLowerCase() == 'all') {
      setState(() {
        error = text.isEmpty
            ? 'Enter a category name.'
            : 'Choose a name other than All.';
      });
      return;
    }
    if (rate == null || rate < 0 || rate > 100) {
      setState(() {
        error = 'Enter a whole percentage from 0 to 100.';
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final row = widget.category;
      await widget.api.call(
        row == null ? '/admin/categories' : '/admin/categories/${row['id']}',
        method: row == null ? 'POST' : 'PUT',
        data: {'name': text, 'suggestPercent': rate},
      );
      if (mounted) Navigator.pop(context, true);
    } catch (ex) {
      if (mounted)
        setState(() {
          error = ex.toString();
        });
    } finally {
      if (mounted)
        setState(() {
          busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.category == null ? 'Create category' : 'Edit category'),
    content: SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: name,
            maxLength: 30,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Category name'),
            onSubmitted: (_) => save(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: percent,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Suggestion rate (%)',
              suffixText: '%',
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Applied to the original price, then adjusted for item condition.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (widget.category != null)
            const Text(
              'Renaming also updates existing listings and transaction history.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(error!, style: const TextStyle(color: Colors.red)),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Saving…' : 'Save'),
      ),
    ],
  );
}

class AdminSupport extends StatefulWidget {
  const AdminSupport({super.key, required this.api});
  final Api api;
  @override
  State<AdminSupport> createState() => _AdminSupportState();
}

class _AdminSupportState extends State<AdminSupport> {
  late Future<List<RowData>> data;
  String query = '', filter = 'All';
  @override
  void initState() {
    super.initState();
    data = widget.api.rows('/admin/support');
  }

  void refresh() => setState(() {
    data = widget.api.rows('/admin/support');
  });
  Future<void> view(RowData row) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _SupportTicketDialog(api: widget.api, ticket: row),
    );
    if (changed == true && mounted) refresh();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 32, 32, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        adminPageHeader('Support Requests', refresh),
        const SizedBox(height: 20),
        adminSearch(
          'Search ID, email or subject',
          (text) => setState(() => query = text.trim().toLowerCase()),
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<RowData>>(
          future: data,
          builder: (context, snapshot) {
            final rows = snapshot.hasData && !snapshot.hasError
                ? snapshot.data!
                      .where(
                        (row) =>
                            "${row['id']} ${row['email']} ${row['subject']}"
                                .toLowerCase()
                                .contains(query),
                      )
                      .toList()
                : null;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in ['All', 'Open', 'Answered'])
                  ChoiceChip(
                    label: Text(
                      rows == null
                          ? mode
                          : '$mode (${rows.where((row) => mode == 'All' || row['status'] == mode).length})',
                    ),
                    selected: filter == mode,
                    onSelected: (_) => setState(() => filter = mode),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Expanded(
          child: AsyncBody<List<RowData>>(
            future: data,
            onRetry: refresh,
            builder: (rows) {
              final visible = rows
                  .where(
                    (row) =>
                        "${row['id']} ${row['email']} ${row['subject']}"
                            .toLowerCase()
                            .contains(query) &&
                        (filter == 'All' || row['status'] == filter),
                  )
                  .toList();
              return AdminTable(
                columns: const [
                  'ID',
                  'EMAIL',
                  'SUBJECT',
                  'STATUS',
                  'CREATED',
                  'ACTION',
                ],
                sortKeys: [
                  for (final row in visible)
                    [
                      row['id'],
                      row['email'],
                      row['subject'],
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
                        DataCell(adminCell(value(row, 'email'))),
                        DataCell(adminCell(value(row, 'subject'))),
                        DataCell(Pill(value(row, 'status'), color: adminBlue)),
                        DataCell(adminCell(adminDate(row['created_at']))),
                        DataCell(
                          adminAction(
                            'View support request',
                            Icons.visibility_outlined,
                            () => view(row),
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
}

class _SupportTicketDialog extends StatefulWidget {
  const _SupportTicketDialog({required this.api, required this.ticket});
  final Api api;
  final RowData ticket;
  @override
  State<_SupportTicketDialog> createState() => _SupportTicketDialogState();
}

class _SupportTicketDialogState extends State<_SupportTicketDialog> {
  final reply = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    reply.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (busy) return;
    if (reply.text.trim().isEmpty) {
      setState(() => error = 'Enter a reply.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.api.send('/admin/support/${widget.ticket['id']}/reply', {
        'reply': reply.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Support request #${widget.ticket['id']}'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('From: ${value(widget.ticket, 'email')}'),
            const SizedBox(height: 8),
            Text(
              value(widget.ticket, 'subject'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SelectableText(value(widget.ticket, 'message')),
            const SizedBox(height: 16),
            if (widget.ticket['status'] == 'Open') ...[
              const Text('Your reply will be emailed to the user.'),
              const SizedBox(height: 8),
              TextField(
                controller: reply,
                maxLength: 2000,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: 'Reply',
                  errorText: error,
                ),
              ),
            ] else ...[
              const Text(
                'Sent reply',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SelectableText(value(widget.ticket, 'response')),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      if (widget.ticket['status'] == 'Open')
        FilledButton(
          onPressed: busy ? null : send,
          child: const Text('Send Reply'),
        ),
    ],
  );
}

class AdminExchanges extends StatefulWidget {
  const AdminExchanges({super.key, required this.api});
  final Api api;
  @override
  State<AdminExchanges> createState() => _AdminExchangesState();
}

class _AdminExchangesState extends State<AdminExchanges> {
  late Future<List<RowData>> data;
  String query = '', filter = 'All';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    data = widget.api.rows('/admin/exchanges');
  }

  void refresh() => setState(() {
    data = widget.api.rows('/admin/exchanges');
  });

  Future<void> edit([RowData? row]) async {
    RowData? owner;
    if (row == null) {
      try {
        final users = (await widget.api.rows('/admin/users'))
            .where(
              (u) =>
                  u['role'] == 'STUDENT' &&
                  exchangeFlag(u['verified']) &&
                  !exchangeFlag(u['suspended']) &&
                  !exchangeFlag(u['deleted']),
            )
            .toList();
        if (!mounted) return;
        owner = await showDialog<RowData>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: const Text('Select a contributor'),
            children: [
              SizedBox(
                width: 420,
                height: 320,
                child: users.isEmpty
                    ? const Center(
                        child: Text('No active verified users found.'),
                      )
                    : ListView(
                        children: [
                          for (final u in users)
                            SimpleDialogOption(
                              onPressed: () => Navigator.pop(ctx, u),
                              child: ListTile(
                                title: Text(value(u, 'name')),
                                subtitle: Text(value(u, 'email')),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        );
        if (owner == null || !mounted) return;
      } catch (ex) {
        if (mounted) notice(context, ex.toString());
        return;
      }
    }
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          AdminExchangeEditor(api: widget.api, item: row, owner: owner),
    );
    if (saved == true && mounted) {
      notice(context, 'Exchange item saved.');
      refresh();
    }
  }

  Future<void> toggle(RowData row, bool restore) async {
    if (busy) return;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => ListingModerationReasonDialog(
        restore: restore,
        title: value(row, 'title'),
        exchange: true,
      ),
    );
    if (reason == null) return;
    if (!mounted) return;
    setState(() => busy = true);
    try {
      final path = '/admin/exchanges/${row['id']}';
      if (restore) {
        await widget.api.send('$path/restore', {'reason': reason});
      } else {
        await widget.api.call(path, method: 'DELETE', data: {'reason': reason});
      }
      if (mounted) {
        notice(context, restore ? 'Item restored.' : 'Item removed.');
        refresh();
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stopExchange(RowData row) async {
    if (busy) return;
    final matched = row['recipient'] != null;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => ExchangeStopReasonDialog(matched: matched),
    );
    if (reason == null) return;
    if (!mounted || busy) return;
    setState(() => busy = true);
    try {
      await widget.api.send('/admin/exchanges/${row['id']}/cancel', {
        'reason': reason,
      });
      if (mounted) {
        notice(context, matched ? 'Exchange cancelled.' : 'Waiting stopped.');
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

  void view(RowData row) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(value(row, 'title')),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 220,
                width: double.infinity,
                child: ItemPhoto(row, fit: BoxFit.contain),
              ),
              const SizedBox(height: 16),
              Text('ID: ${row['id']}'),
              Text(
                'Contributor: ${value(row, 'owner_name')} (${value(row, 'owner_email')})',
              ),
              Text('Pool status: ${exchangePoolStatus(row)}'),
              Text(
                'Received by: ${row['recipient_name'] ?? 'Not yet matched'}',
              ),
              Text(
                'Contributor exchanged: ${exchangeFlag(row['has_exchanged']) ? 'Yes' : 'No'}',
              ),
              const SizedBox(height: 12),
              const Text(
                'Description',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                value(row, 'description').isEmpty
                    ? 'No description'
                    : value(row, 'description'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 32, 32, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        adminPageHeader('Exchange Management', refresh),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            adminSearch(
              'Search ID, item or contributor',
              (v) => setState(() => query = v.toLowerCase().trim()),
            ),
          ],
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
                        (r) =>
                            ('${r['id']} ${r['title']} ${r['owner_name']} ${r['owner_email']} ${r['recipient_name'] ?? ''}')
                                .toLowerCase()
                                .contains(query),
                      )
                      .toList()
                : null;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in [
                  'All',
                  'Available',
                  'Waiting',
                  'Awaiting confirmation',
                  'Matched',
                  'Finished',
                  'Cancelled',
                  'Removed',
                ])
                  ChoiceChip(
                    label: Text(
                      matching == null
                          ? f
                          : '$f (${f == 'All' ? matching.length : matching.where((r) => exchangePoolStatus(r) == f).length})',
                    ),
                    selected: filter == f,
                    onSelected: (_) => setState(() => filter = f),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Expanded(
          child: AsyncBody<List<RowData>>(
            future: data,
            onRetry: refresh,
            builder: (rows) {
              final visible = rows
                  .where(
                    (r) =>
                        ('${r['id']} ${r['title']} ${r['owner_name']} ${r['owner_email']} ${r['recipient_name'] ?? ''}')
                            .toLowerCase()
                            .contains(query) &&
                        (filter == 'All' || exchangePoolStatus(r) == filter),
                  )
                  .toList();
              return AdminTable(
                columns: const [
                  'ID',
                  'PHOTO',
                  'ITEM',
                  'CONTRIBUTOR',
                  'STATUS',
                  'RECEIVED BY',
                  'EXCHANGED',
                  'ACTION',
                ],
                sortKeys: [
                  for (final r in visible)
                    [
                      r['id'],
                      r['title'],
                      r['title'],
                      r['owner_name'],
                      exchangePoolStatus(r),
                      r['recipient_name'],
                      exchangeFlag(r['has_exchanged']) ? 'Yes' : 'No',
                      null,
                    ],
                ],
                rows: [
                  for (final r in visible)
                    DataRow(
                      cells: [
                        DataCell(adminCell(value(r, 'id'))),
                        DataCell(
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: ItemPhoto(r, fit: BoxFit.contain, radius: 6),
                          ),
                        ),
                        DataCell(adminCell(value(r, 'title'))),
                        DataCell(adminCell(value(r, 'owner_name'))),
                        DataCell(
                          adminCell(
                            exchangeFlag(r['removed'])
                                ? removalLabel(r)
                                : exchangePoolStatus(r),
                          ),
                        ),
                        DataCell(
                          adminCell(r['recipient_name']?.toString() ?? '—'),
                        ),
                        DataCell(
                          adminCell(
                            exchangeFlag(r['has_exchanged']) ? 'Yes' : 'No',
                          ),
                        ),
                        DataCell(
                          Wrap(
                            spacing: 2,
                            children: [
                              adminAction(
                                'View exchange item',
                                Icons.visibility_outlined,
                                () => view(r),
                              ),
                              if (!exchangeFlag(r['removed']) &&
                                  !exchangeFlag(r['cancelled']) &&
                                  !exchangeFlag(r['finished']) &&
                                  (exchangeFlag(r['waiting']) ||
                                      r['recipient'] != null))
                                adminAction(
                                  'Stop exchange',
                                  Icons.block_outlined,
                                  busy ? null : () => stopExchange(r),
                                  danger: true,
                                ),
                              if (r['recipient'] == null &&
                                  !exchangeFlag(r['has_exchanged']) &&
                                  !exchangeFlag(r['waiting'])) ...[
                                if (!exchangeFlag(r['removed']) ||
                                    r['removed_by'] == 'Admin')
                                  adminAction(
                                    exchangeFlag(r['removed'])
                                        ? 'Restore exchange item'
                                        : 'Remove exchange item',
                                    exchangeFlag(r['removed'])
                                        ? Icons.restore
                                        : Icons.delete_outline,
                                    busy
                                        ? null
                                        : () => toggle(
                                            r,
                                            exchangeFlag(r['removed']),
                                          ),
                                    danger: !exchangeFlag(r['removed']),
                                  ),
                              ],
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
}

class AdminExchangeEditor extends StatefulWidget {
  const AdminExchangeEditor({
    super.key,
    required this.api,
    this.item,
    this.owner,
  });
  final Api api;
  final RowData? item, owner;
  @override
  State<AdminExchangeEditor> createState() => _AdminExchangeEditorState();
}

class _AdminExchangeEditorState extends State<AdminExchangeEditor> {
  late final TextEditingController title, description;
  String? photo, error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    title = TextEditingController(
      text: widget.item?['title']?.toString() ?? '',
    );
    description = TextEditingController(
      text: widget.item?['description']?.toString() ?? '',
    );
    photo = widget.item?['image']?.toString();
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> choosePhoto() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 80,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > 2000000 || bytes.length < 12)
        throw const ApiException('Choose an image smaller than 2 MB.');
      final mime = switch (bytes) {
        [255, 216, ...] => 'jpeg',
        [137, 80, 78, 71, ...] => 'png',
        [82, 73, 70, 70, _, _, _, _, 87, 69, 66, 80, ...] => 'webp',
        _ => throw const ApiException('Choose a JPEG, PNG or WebP image.'),
      };
      if (mounted)
        setState(() {
          photo = 'data:image/$mime;base64,${base64Encode(bytes)}';
          error = null;
        });
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    }
  }

  Future<void> save() async {
    if (busy) return;
    if (title.text.trim().isEmpty ||
        (widget.item == null && (photo == null || photo!.isEmpty))) {
      setState(() => error = 'Enter an item name and add a photo.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final input = <String, dynamic>{
        'title': title.text.trim(),
        'description': description.text.trim(),
        'image': photo,
        if (widget.owner != null) 'owner': widget.owner!['id'],
      };
      if (widget.item == null) {
        await widget.api.send('/admin/exchanges', input);
      } else {
        await widget.api.call(
          '/admin/exchanges/${widget.item!['id']}',
          method: 'PUT',
          data: input,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (ex) {
      if (mounted) setState(() => error = ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.item == null ? 'Create exchange item' : 'Edit exchange item',
    ),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Contributor: ${widget.owner?['name'] ?? widget.item?['owner_name'] ?? ''}',
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 120,
              child: ItemPhoto({'image': photo}, fit: BoxFit.contain),
            ),
            TextButton.icon(
              onPressed: busy ? null : choosePhoto,
              icon: const Icon(Icons.photo_outlined),
              label: const Text('Choose photo'),
            ),
            TextField(
              controller: title,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Item name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: description,
              maxLength: 2000,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
            ),
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Saving…' : 'Save'),
      ),
    ],
  );
}
