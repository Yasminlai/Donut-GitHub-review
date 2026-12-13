part of 'main.dart';

List<String> listingPhotos(RowData row) {
  final raw = value(row, 'image');
  if (raw.startsWith('data:image/')) return [raw];
  if (raw.startsWith('[')) {
    try {
      return (jsonDecode(raw) as List).whereType<String>().toList();
    } catch (_) {
      return [];
    }
  }
  return [];
}

class ItemPhoto extends StatelessWidget {
  const ItemPhoto(
    this.row, {
    super.key,
    this.radius = 0,
    this.fit = BoxFit.cover,
  });
  final RowData row;
  final double radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: const Color(0xffeef0f3),
      child: Center(
        child: Icon(
          switch (row['category']) {
            'Books' => Icons.menu_book_rounded,
            'Electronics' => Icons.calculate_rounded,
            'Clothing' => Icons.checkroom_rounded,
            'Stationery' => Icons.edit_rounded,
            _ => Icons.inventory_2_rounded,
          },
          color: const Color(0xff9ba2af),
          size: 40,
        ),
      ),
    );
    final photos = listingPhotos(row);
    final image = photos.isEmpty ? '' : photos.first;
    Widget child = placeholder;
    if (image.startsWith('data:image/')) {
      try {
        child = Image.memory(
          base64Decode(image.split(',').last),
          fit: fit,
          width: double.infinity,
          height: double.infinity,
          errorBuilder: (_, _, _) => placeholder,
        );
      } on FormatException {
        child = placeholder;
      }
    }
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
  }
}

Widget selectField(
  String? label,
  String active,
  List<String> options,
  ValueChanged<String> change,
) => DropdownButtonFormField<String>(
  initialValue: active,
  isExpanded: true,
  decoration: InputDecoration(labelText: label),
  items: options
      .map((item) => DropdownMenuItem(value: item, child: Text(item)))
      .toList(),
  onChanged: (item) {
    if (item != null) change(item);
  },
);

class ListingEditor extends StatefulWidget {
  const ListingEditor({super.key, required this.api, this.item, this.seller});
  final Api api;
  final RowData? item;
  final int? seller;
  @override
  State<ListingEditor> createState() => _ListingEditorState();
}

class _ListingEditorState extends State<ListingEditor> {
  late final TextEditingController title, price, description, meetup;
  final original = TextEditingController();
  late String category, condition, status;
  late List<String> photos;
  late Future<List<RowData>> categoryData;
  List<String> categoryOptions = [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    final row = widget.item ?? {};
    title = TextEditingController(text: value(row, 'title'));
    price = TextEditingController(text: value(row, 'price'));
    description = TextEditingController(text: value(row, 'description'));
    meetup = TextEditingController(text: value(row, 'meetup'));
    category = row['category'] as String? ?? 'Books';
    condition = switch (row['condition_name']) {
      'Good' => 'Used: Good',
      'Fair' => 'Used: Fair',
      final String name => name,
      _ => 'New',
    };
    status = row['status'] as String? ?? 'Available';
    photos = listingPhotos(row);
    categoryData = loadCategories();
  }

  Future<List<RowData>> loadCategories() async {
    final rows = await widget.api.rows('/categories');
    final names = [for (final row in rows) value(row, 'name')];
    if (mounted) {
      setState(() {
        categoryOptions = names;
        if (names.isNotEmpty && !names.contains(category))
          category = names.first;
      });
    }
    return rows;
  }

  @override
  void dispose() {
    for (final c in [title, price, description, meetup, original]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> pickImage() async {
    try {
      final selected = await ImagePicker().pickMultiImage(
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 80,
      );
      if (selected.isEmpty) return;
      if (selected.length + photos.length > 4) {
        throw const ApiException('Choose up to 4 images in total.');
      }
      final added = <String>[];
      for (final image in selected) {
        final bytes = await image.readAsBytes();
        if (bytes.length > 2000000 || bytes.length < 12) {
          throw const ApiException('Choose an image smaller than 2 MB.');
        }
        final mime = switch (bytes) {
          [255, 216, ...] => 'jpeg',
          [137, 80, 78, 71, ...] => 'png',
          [82, 73, 70, 70, _, _, _, _, 87, 69, 66, 80, ...] => 'webp',
          _ => throw const ApiException('Choose a JPEG, PNG or WebP image.'),
        };
        added.add('data:image/$mime;base64,${base64Encode(bytes)}');
      }
      if (mounted) setState(() => photos.addAll(added));
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    }
  }

  Future<void> suggest() async {
    final amount = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Auto-suggest Price'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$category · $condition',
              style: const TextStyle(color: muted),
            ),
            const SizedBox(height: 8),
            input(
              original,
              'Current retail price (RM)',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, original.text),
            child: const Text('Suggest Price'),
          ),
        ],
      ),
    );
    if (!mounted || amount == null) return;
    setState(() => busy = true);
    try {
      final result = await widget.api.send('/suggestions', {
        'category': category,
        'condition': condition,
        'title': title.text.trim(),
        'original': amount,
      });
      if (mounted) {
        final suggested = (result['price'] as num).toStringAsFixed(2);
        final count = result['count'] as int;
        final median = result['median'];
        final apply = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Price reference'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Rule-based suggestion: RM $suggested'),
                const SizedBox(height: 16),
                Text(
                  count == 0
                      ? 'No matching completed transactions in the last 90 days.'
                      : 'Median completed price: ${rm(median, fixed: true)}. $count matching transaction(s) in the last 90 days.',
                ),
                const SizedBox(height: 8),
                const Text(
                  'Matches use the same item title, category and condition.',
                  style: TextStyle(color: muted, fontSize: 13),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Close'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Use suggested price'),
              ),
            ],
          ),
        );
        if (apply == true && mounted) price.text = suggested;
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (photos.isEmpty) {
      notice(context, 'Add at least one photo of your item.');
      return;
    }
    setState(() => busy = true);
    try {
      await widget.api.send('/listings', {
        if (widget.item != null) 'id': widget.item!['id'],
        if (widget.seller != null) 'seller': widget.seller,
        'title': title.text,
        'price': price.text.trim(),
        'category': category,
        'condition': condition,
        'description': description.text,
        'meetup': meetup.text,
        'status': status,
        'images': photos,
      });
      if (mounted) {
        notice(
          context,
          widget.item == null ? 'Listing published.' : 'Listing updated.',
        );
        Navigator.pop(context);
      }
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.item == null ? 'New Listing' : 'Edit Listing'),
      backgroundColor: Colors.white,
    ),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        if (photos.isNotEmpty)
          SizedBox(
            height: 110,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) => Stack(
                children: [
                  SizedBox(
                    width: 100,
                    height: 100,
                    child: ItemPhoto({
                      'image': photos[index],
                      'category': category,
                    }, radius: 16),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: IconButton.filled(
                      tooltip: 'Remove image ${index + 1}',
                      onPressed: busy
                          ? null
                          : () => setState(() => photos.removeAt(index)),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        InkWell(
          onTap: busy || photos.length >= 4 ? null : pickImage,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            height: 110,
            decoration: BoxDecoration(
              color: const Color(0xffeeeef4),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xffd5d8e2), width: 1.5),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.image_rounded,
                  size: 30,
                  color: widget.seller != null ? adminBlue : purple,
                ),
                const SizedBox(height: 8),
                Heading(
                  photos.isEmpty
                      ? 'Upload Images'
                      : 'Add Images (${photos.length}/4)',
                  size: 16,
                  color: widget.seller != null ? adminBlue : purple,
                ),
              ],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8, left: 3),
          child: Text(
            'At least one photo is required (up to 4).',
            style: TextStyle(color: muted, fontSize: 12),
          ),
        ),
        const SizedBox(height: 15),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Title'),
              input(title, 'Item Name'),
              const SizedBox(height: 13),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('Price (RM)'),
                        input(
                          price,
                          '0.00',
                          keyboard: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('Category'),
                        FutureBuilder<List<RowData>>(
                          future: categoryData,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState !=
                                ConnectionState.done)
                              return const LinearProgressIndicator();
                            if (snapshot.hasError)
                              return TextButton(
                                onPressed: () => setState(() {
                                  categoryData = loadCategories();
                                }),
                                child: const Text('Retry categories'),
                              );
                            if (categoryOptions.isEmpty)
                              return const Text(
                                'No categories available.',
                                style: TextStyle(color: muted),
                              );
                            return selectField(
                              null,
                              category,
                              categoryOptions,
                              (v) => setState(() => category = v),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              const FieldLabel('Condition'),
              Wrap(
                spacing: 8,
                children: conditions
                    .map(
                      (item) => ChoiceChip(
                        label: Text(item),
                        selected: item == condition,
                        showCheckmark: false,
                        selectedColor: widget.seller != null
                            ? adminBlue
                            : purple,
                        backgroundColor: field,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          color: item == condition ? Colors.white : muted,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => setState(() => condition = item),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: busy || categoryOptions.isEmpty ? null : suggest,
                icon: const Icon(Icons.auto_fix_high),
                label: const Text('Auto-suggest Price'),
                style: FilledButton.styleFrom(
                  backgroundColor: widget.seller != null
                      ? adminLight
                      : lavender,
                  foregroundColor: widget.seller != null ? adminBlue : purple,
                ),
              ),
              const SizedBox(height: 13),
              const FieldLabel('Description'),
              input(description, 'Describe the item', lines: 3),
              const SizedBox(height: 13),
              const FieldLabel('Meetup Location'),
              input(meetup, 'Campus building or meeting point'),
              const SizedBox(height: 13),
              selectField('Availability', status, [
                'Available',
                'Hidden',
              ], (v) => setState(() => status = v)),
            ],
          ),
        ),
        const SizedBox(height: 15),
        PrimaryButton(
          widget.item == null ? 'Publish Item' : 'Save Changes',
          busy || categoryOptions.isEmpty ? null : save,
        ),
      ],
    ),
  );
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 3, bottom: 5),
    child: Text(
      label,
      style: const TextStyle(color: muted, fontWeight: FontWeight.w700),
    ),
  );
}

class ItemDetails extends StatelessWidget {
  const ItemDetails({
    super.key,
    required this.api,
    required this.item,
    this.own = false,
    this.admin = false,
    this.remove,
    this.isSaved = false,
    this.onSaveChanged,
  });
  final Api api;
  final RowData item;
  final bool own;
  final bool admin;
  final Future<bool> Function(RowData)? remove;
  final bool isSaved;
  final Future<bool> Function(bool)? onSaveChanged;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        children: [
          SizedBox(
            height: 300,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (listingPhotos(item).length <= 1)
                  ItemPhoto(item, fit: BoxFit.contain)
                else
                  PageView(
                    children: listingPhotos(item)
                        .map(
                          (photo) => ItemPhoto({
                            'image': photo,
                            'category': item['category'],
                          }, fit: BoxFit.contain),
                        )
                        .toList(),
                  ),
                if (listingPhotos(item).length > 1)
                  Positioned(
                    bottom: 12,
                    right: 15,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'Swipe for ${listingPhotos(item).length} photos',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                Positioned(
                  left: 18,
                  top: 15,
                  child: IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: ink,
                      overlayColor: Colors.transparent,
                    ),
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                if (!own && !admin)
                  Positioned(
                    right: 18,
                    top: 15,
                    child: IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: purple,
                        overlayColor: Colors.transparent,
                      ),
                      tooltip: 'Report listing',
                      icon: const Icon(Icons.flag_outlined),
                      onPressed: () async {
                        final reason = await showDialog<String>(
                          context: context,
                          builder: (_) => const ListingReportDialog(),
                        );
                        if (reason == null) return;
                        try {
                          await api.send('/listings/${item['id']}/report', {
                            'reason': reason,
                          });
                          if (context.mounted) {
                            notice(context, 'Listing reported.');
                          }
                        } catch (ex) {
                          if (context.mounted) notice(context, ex.toString());
                        }
                      },
                    ),
                  ),
                if (!own && !admin && onSaveChanged != null)
                  Positioned(
                    right: 18,
                    top: 70,
                    child: _SaveProductButton(
                      initiallySaved: isSaved,
                      onChanged: onSaveChanged!,
                    ),
                  ),
              ],
            ),
          ),
          Panel(
            padding: const EdgeInsets.all(23),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Heading(value(item, 'title'), size: 25)),
                    const SizedBox(width: 10),
                    Heading(
                      rm(item['price']),
                      size: 24,
                      color: admin ? adminBlue : purple,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 5,
                  children: [
                    Pill(value(item, 'category'), color: muted),
                    Pill(
                      value(item, 'condition_name'),
                      color: const Color(0xff9a681f),
                    ),
                    Pill(value(item, 'status'), color: green),
                  ],
                ),
                const SizedBox(height: 23),
                const Heading('Description'),
                const SizedBox(height: 8),
                Text(
                  value(item, 'description'),
                  style: const TextStyle(
                    color: Colors.black,
                    height: 1.5,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 22),
                const Heading('Meetup Location'),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: admin ? adminBlue : purple,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        value(item, 'meetup'),
                        style: const TextStyle(
                          color: ink,
                          fontSize: 16,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: field,
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: admin ? adminLight : lavender,
                      child: Heading(
                        initials(value(item, 'seller_name')),
                        color: admin ? adminBlue : purple,
                        size: 16,
                      ),
                    ),
                    title: Text(
                      value(item, 'seller_name'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: const Text('Verified Seller'),
                    trailing: !own && !admin
                        ? IconButton.filled(
                            tooltip: 'Message seller',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: purple,
                              overlayColor: Colors.transparent,
                            ),
                            onPressed: () => openDonutChat(
                              context,
                              api,
                              '/chats/listing/${item['id']}',
                            ),
                            icon: const Icon(Icons.chat_bubble_outline_rounded),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 19),
                if (!own && !admin)
                  PrimaryButton('Submit Request', () async {
                    final sent = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Checkout(api: api, item: item),
                      ),
                    );
                    if (sent == true && context.mounted) Navigator.pop(context);
                  }, icon: Icons.shopping_bag_rounded),
                if (remove != null && item['status'] != 'Removed')
                  PrimaryButton('Remove Listing', () async {
                    if (await remove!(item) && context.mounted) {
                      Navigator.pop(context);
                    }
                  }),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class ListingReportDialog extends StatefulWidget {
  const ListingReportDialog({super.key});
  @override
  State<ListingReportDialog> createState() => _ListingReportDialogState();
}

class _ListingReportDialogState extends State<ListingReportDialog> {
  final reason = TextEditingController();
  bool invalid = false;
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Report listing'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tell the administrator why this listing needs review.'),
            const SizedBox(height: 12),
            TextField(
              controller: reason,
              maxLength: 200,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Reason',
                errorText: invalid ? 'Please enter a reason.' : null,
              ),
            ),
            SuggestedReasons(
              controller: reason,
              options: const [
                'Misleading information',
                'Prohibited item',
                'Suspected scam',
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
            setState(() => invalid = true);
            return;
          }
          Navigator.pop(context, text);
        },
        child: const Text('Submit Report'),
      ),
    ],
  );
}

class _SaveProductButton extends StatefulWidget {
  const _SaveProductButton({
    required this.initiallySaved,
    required this.onChanged,
  });
  final bool initiallySaved;
  final Future<bool> Function(bool) onChanged;
  @override
  State<_SaveProductButton> createState() => _SaveProductButtonState();
}

class _SaveProductButtonState extends State<_SaveProductButton> {
  late bool saved = widget.initiallySaved;
  bool busy = false;
  Future<void> toggle() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final next = !saved;
      if (await widget.onChanged(next) && mounted) setState(() => saved = next);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton.filled(
    tooltip: saved ? 'Unsave item' : 'Save item',
    onPressed: busy ? null : toggle,
    icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
    style: IconButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: purple,
      overlayColor: Colors.transparent,
    ),
  );
}

class Checkout extends StatefulWidget {
  const Checkout({super.key, required this.api, required this.item});
  final Api api;
  final RowData item;
  @override
  State<Checkout> createState() => _CheckoutState();
}

class _CheckoutState extends State<Checkout> {
  String payment = cash;
  bool busy = false;
  bool sent = false;
  DateTime? meetupAt;

  Future<void> send() async {
    if (meetupAt == null || !meetupAt!.isAfter(DateTime.now())) {
      notice(context, 'Choose a future meetup date and time.');
      return;
    }
    if (busy) return;
    if (!await confirm(
          context,
          'Send purchase request?',
          'Send a request for ${widget.item['title']} with meetup time ${formatMeetup(meetupAt!)}?',
        ) ||
        !mounted ||
        busy) {
      return;
    }
    setState(() => busy = true);
    try {
      await widget.api.send('/requests', {
        'listing': widget.item['id'],
        'payment': payment,
        'price': widget.item['price'],
        'meetup': widget.item['meetup'],
        'meetupAt': meetupAt!.toUtc().toIso8601String(),
      });
      if (mounted) setState(() => sent = true);
    } catch (ex) {
      if (mounted) notice(context, ex.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (sent) {
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 62,
                      backgroundColor: Color(0xffe6faec),
                      child: CircleAvatar(
                        radius: 46,
                        backgroundColor: Color(0xffcff4db),
                        child: Icon(
                          Icons.check_rounded,
                          color: green,
                          size: 50,
                        ),
                      ),
                    ),
                    const SizedBox(height: 23),
                    const Heading('Request Sent!', size: 27),
                    const SizedBox(height: 9),
                    const Text(
                      'Your request has been sent to the seller. Check Requests for their response.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, fontSize: 16, height: 1.4),
                    ),
                    const SizedBox(height: 31),
                    PrimaryButton(
                      'Back to Home',
                      () => Navigator.pop(context, true),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final item = widget.item;
    return Scaffold(
      appBar: AppBar(title: const Text('Request Details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Heading('Product Summary'),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: SizedBox.square(
                    dimension: 50,
                    child: ItemPhoto(item, radius: 11),
                  ),
                  title: Text(
                    value(item, 'title'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Qty: 1'),
                  trailing: Heading(rm(item['price']), size: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Heading('Meetup Location'),
                const SizedBox(height: 10),
                Text(
                  value(item, 'meetup'),
                  style: const TextStyle(color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Heading('Preferred Meetup Date & Time'),
                const SizedBox(height: 8),
                Text(
                  meetupAt == null
                      ? 'Choose a time for the seller to review.'
                      : formatMeetup(meetupAt!),
                  style: const TextStyle(color: muted),
                ),
                TextButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final chosen = await chooseMeetup(context, meetupAt);
                          if (chosen != null && mounted) {
                            setState(() => meetupAt = chosen);
                          }
                        },
                  icon: const Icon(Icons.event_outlined),
                  label: const Text('Choose date and time'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Heading('Payment Method'),
                const SizedBox(height: 10),
                for (final (option, label, icon) in [
                  (cash, 'Cash on Delivery (Meetup)', Icons.payments_outlined),
                  (wallet, wallet, Icons.qr_code_rounded),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: payment == option
                              ? purple
                              : const Color(0xffe8e9ef),
                        ),
                      ),
                      tileColor: payment == option
                          ? lavender.withValues(alpha: .45)
                          : Colors.white,
                      leading: Icon(icon, color: purple),
                      title: Text(
                        label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: Icon(
                        payment == option
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: payment == option ? purple : muted,
                      ),
                      onTap: busy
                          ? null
                          : () => setState(() => payment = option),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Panel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Payment',
                    style: TextStyle(color: muted, fontSize: 15),
                  ),
                  Heading(rm(item['price'], fixed: true), size: 23),
                ],
              ),
              const SizedBox(height: 12),
              PrimaryButton('Confirm Request', busy ? null : send),
            ],
          ),
        ),
      ),
    );
  }
}

class MyListings extends StatefulWidget {
  const MyListings({super.key, required this.api});
  final Api api;
  @override
  State<MyListings> createState() => _MyListingsState();
}

class _MyListingsState extends State<MyListings> {
  late Future<List<RowData>> data;
  @override
  void initState() {
    super.initState();
    data = widget.api.rows('/listings?view=mine');
  }

  void refresh() => setState(() {
    data = widget.api.rows('/listings?view=mine');
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Listings'),
      actions: [
        IconButton(
          tooltip: 'New Listing',
          onPressed: () => edit(null),
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    body: AsyncBody(
      future: data,
      onRetry: refresh,
      builder: (rows) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (rows.isEmpty) const Empty('You have no listings yet.'),
          for (final item in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Panel(
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: SizedBox.square(
                        dimension: 48,
                        child: ItemPhoto(item, radius: 10),
                      ),
                      title: Heading(value(item, 'title'), size: 16),
                      subtitle: Text(rm(item['price'], fixed: true)),
                      trailing: Pill(value(item, 'status')),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (item['status'] == 'Available' ||
                            item['status'] == 'Hidden')
                          TextButton.icon(
                            onPressed: () {
                              if (item['has_pending_requests'] == true ||
                                  item['has_pending_requests'] == 1) {
                                notice(
                                  context,
                                  'Resolve pending purchase requests before editing this item.',
                                );
                                return;
                              }
                              edit(item);
                            },
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit'),
                          ),
                        TextButton.icon(
                          onPressed: () async {
                            if (item['status'] == 'Reserved') {
                              notice(
                                context,
                                'This item has an approved transaction and cannot be removed while the transaction is in progress.',
                              );
                              return;
                            }
                            if (await deleteItem(context, widget.api, item) &&
                                mounted) {
                              refresh();
                            }
                          },
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Delete'),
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
  );

  Future<void> edit(RowData? item) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ListingEditor(api: widget.api, item: item),
      ),
    );
    if (mounted) refresh();
  }
}

Future<bool> deleteItem(BuildContext context, Api api, RowData row) async {
  if (!await confirm(
    context,
    'Remove listing?',
    '“${row['title']}” will be removed from the marketplace.',
  )) {
    return false;
  }
  try {
    await api.call('/listings/${row['id']}', method: 'DELETE');
    if (context.mounted) notice(context, 'Listing removed.');
    return true;
  } catch (ex) {
    if (context.mounted) notice(context, ex.toString());
    return false;
  }
}
