import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _canvas = Color(0xFFF7F3EC);
const _surface = Color(0xFFFFFCF7);
const _ink = Color(0xFF20221E);
const _secondary = Color(0xFF6F716A);
const _moss = Color(0xFF64725B);
const _coral = Color(0xFFDF7057);
const _butter = Color(0xFFE7C966);
const _border = Color(0xFFDED8CD);

const storeMediaSceneIds = <String>[
  'wardrobe',
  'anchor',
  'studio',
  'assistant',
  'looks',
  'importer',
];

void runStoreMediaApp({required String sceneId}) {
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: _canvas,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(StoreMediaApp(sceneId: sceneId));
}

class StoreMediaApp extends StatelessWidget {
  final String sceneId;
  final Key? captureKey;

  const StoreMediaApp({super.key, required this.sceneId, this.captureKey});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: _canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _moss,
          brightness: Brightness.light,
          surface: _surface,
        ),
        fontFamily: 'OOTDSans',
      ),
      home: captureKey == null
          ? StoreMediaScene(sceneId: sceneId)
          : RepaintBoundary(
              key: captureKey,
              child: StoreMediaScene(sceneId: sceneId),
            ),
    );
  }
}

class StoreMediaScene extends StatelessWidget {
  final String sceneId;

  const StoreMediaScene({super.key, required this.sceneId});

  @override
  Widget build(BuildContext context) {
    return switch (sceneId) {
      'anchor' => const _StudioScene(anchorOnly: true),
      'studio' => const _StudioScene(),
      'assistant' => const _StudioScene(showAssistant: true),
      'looks' => const _LooksScene(),
      'importer' => const _ImporterScene(),
      _ => const _WardrobeScene(),
    };
  }
}

class _EditorialHeading extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? detail;

  const _EditorialHeading({
    required this.eyebrow,
    required this.title,
    this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: const TextStyle(
            color: _coral,
            fontWeight: FontWeight.w700,
            fontSize: 12,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontFamily: 'OOTDSerif',
            fontWeight: FontWeight.w600,
            fontSize: 38,
            height: .95,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: 9),
          Text(
            detail!,
            style: const TextStyle(color: _secondary, fontSize: 14),
          ),
        ],
      ],
    );
  }
}

class _WardrobeScene extends StatelessWidget {
  const _WardrobeScene();

  @override
  Widget build(BuildContext context) {
    return _AppShell(
      activeTab: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 92),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _EditorialHeading(
                eyebrow: 'Your closet',
                title: 'Your wardrobe',
                detail: '12 pieces · 2 ready to rewear',
              ),
              const SizedBox(height: 22),
              const _SearchField(),
              const SizedBox(height: 14),
              const _PillRow(labels: ['All', 'Favourites', 'Tops', 'Bottoms']),
              const SizedBox(height: 18),
              Expanded(
                child: GridView.count(
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: MediaQuery.sizeOf(context).width > 700
                      ? 4
                      : 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: .78,
                  children: const [
                    _GarmentCard(
                      label: 'Linen shirt',
                      type: _GarmentType.shirt,
                      color: _coral,
                    ),
                    _GarmentCard(
                      label: 'Wide-leg trouser',
                      type: _GarmentType.trousers,
                      color: _butter,
                    ),
                    _GarmentCard(
                      label: 'Sunday dress',
                      type: _GarmentType.dress,
                      color: _moss,
                    ),
                    _GarmentCard(
                      label: 'Everyday sneaker',
                      type: _GarmentType.shoe,
                      color: Color(0xFFB7B0A5),
                    ),
                    _GarmentCard(
                      label: 'Blue knit',
                      type: _GarmentType.shirt,
                      color: Color(0xFF7994A4),
                    ),
                    _GarmentCard(
                      label: 'Market tote',
                      type: _GarmentType.bag,
                      color: Color(0xFFB88562),
                    ),
                    _GarmentCard(
                      label: 'Dinner jacket',
                      type: _GarmentType.jacket,
                      color: _ink,
                    ),
                    _GarmentCard(
                      label: 'Silk scarf',
                      type: _GarmentType.scarf,
                      color: Color(0xFFB46D78),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudioScene extends StatelessWidget {
  final bool anchorOnly;
  final bool showAssistant;

  const _StudioScene({this.anchorOnly = false, this.showAssistant = false});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isTablet = width > 700;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                const _StudioTopBar(),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: _PillRow(labels: ['Casual Day', 'Evening']),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      isTablet ? 90 : 16,
                      4,
                      isTablet ? 90 : 16,
                      showAssistant ? 165 : 86,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _surface,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: _border),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            left: isTablet ? width * .18 : 34,
                            top: isTablet ? 48 : 42,
                            width: isTablet ? 250 : 155,
                            height: isTablet ? 265 : 190,
                            child: const _CanvasGarment(
                              type: _GarmentType.shirt,
                              color: _coral,
                              pinned: true,
                            ),
                          ),
                          if (!anchorOnly)
                            Positioned(
                              right: isTablet ? width * .18 : 31,
                              top: isTablet ? 215 : 205,
                              width: isTablet ? 240 : 150,
                              height: isTablet ? 280 : 205,
                              child: _CanvasGarment(
                                type: _GarmentType.trousers,
                                color: showAssistant
                                    ? const Color(0xFF7891A0)
                                    : _butter,
                                preview: showAssistant,
                              ),
                            ),
                          if (!anchorOnly)
                            Positioned(
                              left: isTablet ? width * .24 : 55,
                              bottom: isTablet ? 66 : 45,
                              width: isTablet ? 220 : 145,
                              height: isTablet ? 120 : 88,
                              child: const _CanvasGarment(
                                type: _GarmentType.shoe,
                                color: Color(0xFFB7B0A5),
                              ),
                            ),
                          if (anchorOnly)
                            const Positioned(
                              right: 44,
                              bottom: 96,
                              child: _EmptyTarget(label: 'Add a bottom'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: showAssistant
                  ? const _AssistantSheet()
                  : Row(
                      children: [
                        Expanded(
                          child: _OutlineButton(
                            label: anchorOnly ? 'Add piece' : 'Suggest next',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _FilledButton(
                            label: anchorOnly
                                ? 'Add the base pieces'
                                : 'Save this look',
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LooksScene extends StatelessWidget {
  const _LooksScene();

  @override
  Widget build(BuildContext context) {
    return _AppShell(
      activeTab: 2,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 92),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _EditorialHeading(
                eyebrow: 'Your looks',
                title: 'Worth repeating',
                detail: '8 saved looks · 3 worn this month',
              ),
              const SizedBox(height: 20),
              const _PillRow(labels: ['Recent', 'Favourites', 'Most worn']),
              const SizedBox(height: 18),
              Expanded(
                child: GridView.count(
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: MediaQuery.sizeOf(context).width > 700
                      ? 3
                      : 2,
                  childAspectRatio: .72,
                  crossAxisSpacing: 13,
                  mainAxisSpacing: 13,
                  children: const [
                    _LookCard(
                      name: 'Sunday market',
                      top: _coral,
                      bottom: _butter,
                    ),
                    _LookCard(
                      name: 'Blue-hour dinner',
                      top: _ink,
                      bottom: Color(0xFF7891A0),
                    ),
                    _LookCard(
                      name: 'Slow Saturday',
                      top: Color(0xFF7994A4),
                      bottom: Color(0xFFC1A88E),
                    ),
                    _LookCard(
                      name: 'Green room',
                      top: _moss,
                      bottom: Color(0xFFB7B0A5),
                    ),
                    _LookCard(
                      name: 'Warm weather',
                      top: Color(0xFFE5A47A),
                      bottom: Color(0xFFF0DCA4),
                    ),
                    _LookCard(
                      name: 'Gallery afternoon',
                      top: Color(0xFFB46D78),
                      bottom: _ink,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImporterScene extends StatelessWidget {
  const _ImporterScene();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.close, color: _ink),
                  const SizedBox(width: 18),
                  const Expanded(
                    child: _EditorialHeading(
                      eyebrow: 'Add pieces',
                      title: 'A few at a time',
                      detail:
                          'Review the suggestions before they join your wardrobe.',
                    ),
                  ),
                  DecoratedBox(
                    decoration: const BoxDecoration(
                      color: _butter,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(13),
                      child: Text(
                        '6',
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Expanded(
                child: GridView.count(
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: MediaQuery.sizeOf(context).width > 700
                      ? 3
                      : 2,
                  childAspectRatio: .75,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  children: const [
                    _ImportCard(
                      label: 'Shirt',
                      type: _GarmentType.shirt,
                      color: _coral,
                    ),
                    _ImportCard(
                      label: 'Trousers',
                      type: _GarmentType.trousers,
                      color: _butter,
                    ),
                    _ImportCard(
                      label: 'Dress',
                      type: _GarmentType.dress,
                      color: _moss,
                    ),
                    _ImportCard(
                      label: 'Sneakers',
                      type: _GarmentType.shoe,
                      color: Color(0xFFB7B0A5),
                    ),
                    _ImportCard(
                      label: 'Jacket',
                      type: _GarmentType.jacket,
                      color: _ink,
                    ),
                    _ImportCard(
                      label: 'Choose category',
                      type: _GarmentType.scarf,
                      color: Color(0xFFB46D78),
                      needsCategory: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const _FilledButton(label: 'Add 5 pieces'),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppShell extends StatelessWidget {
  final Widget child;
  final int activeTab;

  const _AppShell({required this.child, required this.activeTab});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          child,
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
              decoration: const BoxDecoration(
                color: _surface,
                border: Border(top: BorderSide(color: _border)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _NavItem(
                    icon: Icons.checkroom_outlined,
                    label: 'Wardrobe',
                    active: activeTab == 0,
                  ),
                  const _CreateNav(),
                  _NavItem(
                    icon: Icons.style_outlined,
                    label: 'Looks',
                    active: activeTab == 2,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 15),
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Row(
        children: [
          Icon(Icons.search, color: _secondary),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Search your wardrobe',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _secondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _PillRow extends StatelessWidget {
  final List<String> labels;

  const _PillRow({required this.labels});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: index == 0 ? _moss : _surface,
            border: Border.all(color: index == 0 ? _moss : _border),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            labels[index],
            style: TextStyle(
              color: index == 0 ? Colors.white : _ink,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}

class _GarmentCard extends StatelessWidget {
  final String label;
  final _GarmentType type;
  final Color color;

  const _GarmentCard({
    required this.label,
    required this.type,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: _GarmentArt(type: type, color: color),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: _ink),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StudioTopBar extends StatelessWidget {
  const _StudioTopBar();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(18, 12, 18, 2),
      child: Row(
        children: [
          Icon(Icons.close),
          SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'OUTFIT STUDIO',
                  style: TextStyle(
                    color: _coral,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    letterSpacing: 1.4,
                  ),
                ),
                Text(
                  'Sunday look',
                  style: TextStyle(color: _secondary, fontSize: 12),
                ),
              ],
            ),
          ),
          Icon(Icons.undo, color: _secondary),
          SizedBox(width: 20),
          Icon(Icons.redo, color: _secondary),
        ],
      ),
    );
  }
}

class _CanvasGarment extends StatelessWidget {
  final _GarmentType type;
  final Color color;
  final bool pinned;
  final bool preview;

  const _CanvasGarment({
    required this.type,
    required this.color,
    this.pinned = false,
    this.preview = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        AnimatedOpacity(
          opacity: preview ? .72 : 1,
          duration: Duration.zero,
          child: _GarmentArt(type: type, color: color),
        ),
        if (pinned)
          const Positioned(
            right: 3,
            top: 3,
            child: DecoratedBox(
              decoration: BoxDecoration(color: _moss, shape: BoxShape.circle),
              child: Padding(
                padding: EdgeInsets.all(7),
                child: Icon(Icons.push_pin, color: Colors.white, size: 14),
              ),
            ),
          ),
        if (preview)
          const Positioned(
            left: 2,
            bottom: 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _butter,
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                child: Text(
                  'Preview',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyTarget extends StatelessWidget {
  final String label;

  const _EmptyTarget({required this.label});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 120,
      height: 80,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add, color: _ink),
          const SizedBox(height: 5),
          Text(label, style: const TextStyle(color: _secondary, fontSize: 12)),
        ],
      ),
    );
  }
}

class _AssistantSheet extends StatelessWidget {
  const _AssistantSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24000000),
            blurRadius: 20,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.chat_bubble_outline, size: 18, color: _moss),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'A second opinion',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, color: _ink),
                ),
              ),
              SizedBox(width: 8),
              Text('1 of 3', style: TextStyle(color: _secondary, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'The cooler blue balances the warm shirt while keeping the look relaxed.',
            style: TextStyle(color: _secondary, fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _OutlineButton(label: 'Try another')),
              const SizedBox(width: 10),
              const Expanded(child: _FilledButton(label: 'Apply preview')),
            ],
          ),
        ],
      ),
    );
  }
}

class _LookCard extends StatelessWidget {
  final String name;
  final Color top;
  final Color bottom;

  const _LookCard({
    required this.name,
    required this.top,
    required this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(21),
      ),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned(
                  left: 2,
                  top: 4,
                  right: 35,
                  bottom: 72,
                  child: _GarmentArt(type: _GarmentType.shirt, color: top),
                ),
                Positioned(
                  left: 38,
                  top: 70,
                  right: 0,
                  bottom: 8,
                  child: _GarmentArt(
                    type: _GarmentType.trousers,
                    color: bottom,
                  ),
                ),
                const Positioned(
                  right: 4,
                  top: 3,
                  child: Icon(Icons.favorite, color: _coral, size: 18),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              name,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 3),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Worn recently',
              style: TextStyle(color: _secondary, fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImportCard extends StatelessWidget {
  final String label;
  final _GarmentType type;
  final Color color;
  final bool needsCategory;

  const _ImportCard({
    required this.label,
    required this.type,
    required this.color,
    this.needsCategory = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: needsCategory ? _coral : _border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Expanded(
            child: _GarmentArt(type: type, color: color),
          ),
          const SizedBox(height: 7),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
            decoration: BoxDecoration(
              color: needsCategory ? const Color(0xFFFFE7DF) : _canvas,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: needsCategory ? _coral : _ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
                Icon(
                  needsCategory ? Icons.edit : Icons.check_circle,
                  color: needsCategory ? _coral : _moss,
                  size: 16,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilledButton extends StatelessWidget {
  final String label;

  const _FilledButton({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _coral,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  final String label;

  const _OutlineButton({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(color: _ink, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _CreateNav extends StatelessWidget {
  const _CreateNav();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: _coral, shape: BoxShape.circle),
          child: Padding(
            padding: EdgeInsets.all(10),
            child: Icon(Icons.add, color: Colors.white),
          ),
        ),
        SizedBox(height: 3),
        Text('Create', style: TextStyle(fontSize: 11, color: _ink)),
      ],
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: active ? _moss : _secondary),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: active ? _ink : _secondary,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

enum _GarmentType { shirt, trousers, dress, shoe, bag, jacket, scarf }

class _GarmentArt extends StatelessWidget {
  final _GarmentType type;
  final Color color;

  const _GarmentArt({required this.type, required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GarmentPainter(type: type, color: color),
      size: Size.infinite,
    );
  }
}

class _GarmentPainter extends CustomPainter {
  final _GarmentType type;
  final Color color;

  const _GarmentPainter({required this.type, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final shadow = Paint()..color = const Color(0x16000000);
    final w = size.width;
    final h = size.height;
    Path path;
    switch (type) {
      case _GarmentType.shirt:
      case _GarmentType.jacket:
        path = Path()
          ..moveTo(w * .28, h * .18)
          ..lineTo(w * .06, h * .38)
          ..lineTo(w * .20, h * .57)
          ..lineTo(w * .31, h * .48)
          ..lineTo(w * .31, h * .90)
          ..lineTo(w * .69, h * .90)
          ..lineTo(w * .69, h * .48)
          ..lineTo(w * .80, h * .57)
          ..lineTo(w * .94, h * .38)
          ..lineTo(w * .72, h * .18)
          ..lineTo(w * .58, h * .12)
          ..quadraticBezierTo(w * .50, h * .27, w * .42, h * .12)
          ..close();
        break;
      case _GarmentType.trousers:
        path = Path()
          ..moveTo(w * .25, h * .08)
          ..lineTo(w * .75, h * .08)
          ..lineTo(w * .68, h * .92)
          ..lineTo(w * .52, h * .92)
          ..lineTo(w * .50, h * .46)
          ..lineTo(w * .48, h * .92)
          ..lineTo(w * .32, h * .92)
          ..close();
        break;
      case _GarmentType.dress:
        path = Path()
          ..moveTo(w * .36, h * .10)
          ..quadraticBezierTo(w * .50, h * .28, w * .64, h * .10)
          ..lineTo(w * .70, h * .42)
          ..lineTo(w * .88, h * .92)
          ..lineTo(w * .12, h * .92)
          ..lineTo(w * .30, h * .42)
          ..close();
        break;
      case _GarmentType.shoe:
        path = Path()
          ..moveTo(w * .08, h * .58)
          ..quadraticBezierTo(w * .30, h * .48, w * .48, h * .22)
          ..quadraticBezierTo(w * .66, h * .58, w * .92, h * .62)
          ..quadraticBezierTo(w * .96, h * .86, w * .72, h * .87)
          ..lineTo(w * .18, h * .87)
          ..quadraticBezierTo(w * .05, h * .82, w * .08, h * .58)
          ..close();
        break;
      case _GarmentType.bag:
        path = Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(w * .16, h * .34, w * .68, h * .55),
              Radius.circular(w * .08),
            ),
          )
          ..moveTo(w * .31, h * .37)
          ..quadraticBezierTo(w * .31, h * .05, w * .50, h * .05)
          ..quadraticBezierTo(w * .69, h * .05, w * .69, h * .37);
        break;
      case _GarmentType.scarf:
        path = Path()
          ..moveTo(w * .35, h * .08)
          ..quadraticBezierTo(w * .82, h * .36, w * .55, h * .92)
          ..lineTo(w * .38, h * .75)
          ..quadraticBezierTo(w * .64, h * .35, w * .25, h * .24)
          ..close();
        break;
    }
    canvas.save();
    canvas.translate(0, h * .025);
    canvas.drawPath(path, shadow);
    canvas.restore();
    canvas.drawPath(path, paint);
    if (type == _GarmentType.jacket) {
      canvas.drawLine(
        Offset(w * .5, h * .25),
        Offset(w * .5, h * .88),
        Paint()
          ..color = _surface.withValues(alpha: .55)
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GarmentPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}
