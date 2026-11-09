import 'dart:ui';

import 'package:animations/animations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'booking_screen.dart';
import 'my_bookings_screen.dart';

class ResourceScreen extends StatefulWidget {
  const ResourceScreen({super.key});

  @override
  State<ResourceScreen> createState() => _ResourceScreenState();
}

class _ResourceScreenState extends State<ResourceScreen> {
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _selectedType = 'All';
  bool _onlyLargeCapacity = false;
  bool _showOnlyAvailable = false;

  // 1. Add a variable to hold your stream
  late Stream<QuerySnapshot> _resourcesStream; 

  final List<String> _typeFilters = const [
    'All',
    'Room',
    'Meeting Room',
    'Lab',
    'Projector',
    'Vehicle',
  ];

  @override
  void initState() {
    super.initState();
    // 2. Initialize the stream exactly once here
    _resourcesStream = FirebaseFirestore.instance
        .collection('resources')
        .orderBy('name')
        .snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
  

  Future<void> _refresh() async {
    await FirebaseFirestore.instance.collection('resources').get();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Resources refreshed'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<QueryDocumentSnapshot> _applyFilters(List<QueryDocumentSnapshot> docs) {
    return docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;

      final name = (data['name'] ?? '').toString().toLowerCase();
      final type = (data['type'] ?? '').toString();
      final typeLower = type.toLowerCase();
      final capacity =
          int.tryParse((data['capacity'] ?? '0').toString()) ?? 0;
      final isAvailable = (data['isAvailable'] ?? true) == true;

      final query = _searchQuery.toLowerCase();

      final matchesSearch = query.isEmpty ||
          name.contains(query) ||
          typeLower.contains(query);

      final matchesType =
          _selectedType == 'All' || typeLower == _selectedType.toLowerCase();

      final matchesCapacity = !_onlyLargeCapacity || capacity >= 10;
      final matchesAvailable = !_showOnlyAvailable || isAvailable;

      return matchesSearch &&
          matchesType &&
          matchesCapacity &&
          matchesAvailable;
    }).toList();
  }

  int _countAvailable(List<QueryDocumentSnapshot> docs) {
    return docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return (data['isAvailable'] ?? true) == true;
    }).length;
  }

  int _countLarge(List<QueryDocumentSnapshot> docs) {
    return docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final capacity =
          int.tryParse((data['capacity'] ?? '0').toString()) ?? 0;
      return capacity >= 10;
    }).length;
  }

  void _openBookingOptions({
    required String resourceId,
    required String resourceName,
    required String resourceType,
    required int capacity,
    required bool isAvailable,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true, // <-- ADDED: Allows modal to size dynamically
      builder: (context) {
        return Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView( // <-- ADDED: Prevents RenderFlex overflow
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 46,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        height: 54,
                        width: 54,
                        decoration: BoxDecoration(
                          color: _resourceColor(resourceType).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(
                          _resourceIcon(resourceType),
                          color: _resourceColor(resourceType),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              resourceName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$resourceType • Capacity $capacity',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _statusBadge(isAvailable),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _sheetActionTile(
                    icon: Icons.calendar_month_rounded,
                    title: 'Book now',
                    subtitle: 'Open booking details and continue',
                    color: const Color(0xFF2563EB),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        this.context,
                        MaterialPageRoute(
                          builder: (_) => BookingScreen(
                            resourceId: resourceId,
                            resourceName: resourceName,
                          ),
                        ),
                      );
                    },
                  ),
                  _sheetActionTile(
                    icon: Icons.copy_rounded,
                    title: 'Copy resource name',
                    subtitle: 'Quick copy for forms or sharing',
                    color: const Color(0xFF0F766E),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: resourceName));
                      Navigator.pop(context);
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text('$resourceName copied'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                  _sheetActionTile(
                    icon: Icons.info_outline_rounded,
                    title: 'View summary',
                    subtitle: isAvailable
                        ? 'Currently available to book'
                        : 'Currently unavailable',
                    color: const Color(0xFF7C3AED),
                    onTap: () {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '$resourceName • $resourceType • Capacity $capacity',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showFilterBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true, // <-- ADDED: Allows modal to size dynamically
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setLocalState) {
            return Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView( // <-- ADDED: Prevents RenderFlex overflow
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 48,
                          height: 5,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(100),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Refine results',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Choose quick filters to narrow down resources',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Type',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _typeFilters.map((item) {
                          final selected = item == _selectedType;
                          return ChoiceChip(
                            label: Text(item),
                            selected: selected,
                            onSelected: (_) {
                              setLocalState(() {
                                _selectedType = item;
                              });
                              setState(() {});
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      SwitchListTile(
                        value: _onlyLargeCapacity,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Show capacity 10+ only'),
                        subtitle: const Text('Useful for meeting spaces'),
                        onChanged: (value) {
                          setLocalState(() {
                            _onlyLargeCapacity = value;
                          });
                          setState(() {});
                        },
                      ),
                      SwitchListTile(
                        value: _showOnlyAvailable,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Show available only'),
                        subtitle: const Text('Hide unavailable resources'),
                        onChanged: (value) {
                          setLocalState(() {
                            _showOnlyAvailable = value;
                          });
                          setState(() {});
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                setLocalState(() {
                                  _selectedType = 'All';
                                  _onlyLargeCapacity = false;
                                  _showOnlyAvailable = false;
                                });
                                setState(() {});
                              },
                              child: const Text('Reset'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                Navigator.pop(context);
                              },
                              child: const Text('Apply'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _clearAllFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedType = 'All';
      _onlyLargeCapacity = false;
      _showOnlyAvailable = false;
    });
  }

  static Widget _glassButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Material(
          color: Colors.white.withOpacity(0.12),
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _infoPill({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  static Widget _statusBadge(bool isAvailable) {
    final color =
        isAvailable ? const Color(0xFF059669) : const Color(0xFFDC2626);
    final bg =
        isAvailable ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isAvailable ? 'Available' : 'Busy',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  static Widget _actionButton({
    required IconData icon,
    required String label,
    required Color background,
    required Color foreground,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 46,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: background,
          foregroundColor: foreground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  static Widget _miniToggleChip({
    required String label,
    required IconData icon,
    required bool value,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: value ? const Color(0xFFDBEAFE) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color:
                  value ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: value
                    ? const Color(0xFF1D4ED8)
                    : const Color(0xFF64748B),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: value
                        ? const Color(0xFF1D4ED8)
                        : const Color(0xFF334155),
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value
                      ? const Color(0xFF2563EB)
                      : const Color(0xFFE2E8F0),
                ),
                child: value
                    ? const Icon(
                        Icons.check,
                        size: 12,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _topStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                color: color.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 14),
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _sheetActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Color(0xFF94A3B8),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static IconData _resourceIcon(String type) {
    switch (type.toLowerCase()) {
      case 'meeting room':
      case 'room':
        return Icons.meeting_room_rounded;
      case 'lab':
        return Icons.science_rounded;
      case 'projector':
        return Icons.videocam_rounded;
      case 'vehicle':
        return Icons.directions_car_rounded;
      default:
        return Icons.apps_rounded;
    }
  }

  static Color _resourceColor(String type) {
    switch (type.toLowerCase()) {
      case 'meeting room':
      case 'room':
        return const Color(0xFF2563EB);
      case 'lab':
        return const Color(0xFF7C3AED);
      case 'projector':
        return const Color(0xFFEA580C);
      case 'vehicle':
        return const Color(0xFF059669);
      default:
        return const Color(0xFF0F766E);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: StreamBuilder<QuerySnapshot>(
        // VVV ADD THIS SINGLE LINE VVV
        stream: _resourcesStream, 
        // ^^^ ADD THIS SINGLE LINE ^^^
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const _LoadingView();
          }

          if (snapshot.hasError) {
            return _ErrorState(onRetry: _refresh);
          }

          final allDocs = snapshot.data?.docs ?? [];
          final filteredDocs = _applyFilters(allDocs);
          final availableCount = _countAvailable(allDocs);
          final largeCount = _countLarge(allDocs);

          return RefreshIndicator(
            onRefresh: _refresh,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverAppBar(
                  expandedHeight: 190,
                  pinned: true,
                  elevation: 0,
                  automaticallyImplyLeading: false,
                  backgroundColor: const Color(0xFF0F172A),
                  flexibleSpace: FlexibleSpaceBar(
                    background: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFF0F172A),
                            Color(0xFF1D4ED8),
                            Color(0xFF38BDF8),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: -20,
                            right: -10,
                            child: Container(
                              height: 170,
                              width: 170,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.08),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: -35,
                            left: -5,
                            child: Container(
                              height: 120,
                              width: 120,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.06),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          SafeArea(
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(18, 12, 18, 18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      _glassButton(
                                        icon: Icons.list_alt_rounded,
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const MyBookingsScreen(),
                                            ),
                                          );
                                        },
                                      ),
                                      const Spacer(),
                                      _glassButton(
                                        icon: Icons.tune_rounded,
                                        onTap: _showFilterBottomSheet,
                                      ),
                                      const SizedBox(width: 10),
                                      _glassButton(
                                        icon: Icons.logout_rounded,
                                        onTap: () async {
                                          await FirebaseAuth.instance.signOut();
                                        },
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  const Text(
                                    'Resource Hub',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Smart browsing, quick filters, and cleaner booking flow',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.86),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Column(
                      children: [
                        _SearchBox(
                          controller: _searchController,
                          onChanged: (value) {
                            setState(() {
                              _searchQuery = value.trim();
                            });
                          },
                          onClear: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            _topStatCard(
                              title: 'Total resources',
                              value: '${allDocs.length}',
                              icon: Icons.inventory_2_rounded,
                              color: const Color(0xFF2563EB),
                            ),
                            const SizedBox(width: 12),
                            _topStatCard(
                              title: 'Available now',
                              value: '$availableCount',
                              icon: Icons.check_circle_rounded,
                              color: const Color(0xFF059669),
                            ),
                            const SizedBox(width: 12),
                            _topStatCard(
                              title: 'Large spaces',
                              value: '$largeCount',
                              icon: Icons.groups_rounded,
                              color: const Color(0xFF7C3AED),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 42,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _typeFilters.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final item = _typeFilters[index];
                              final selected = item == _selectedType;

                              return FilterChip(
                                label: Text(item),
                                selected: selected,
                                showCheckmark: false,
                                selectedColor: const Color(0xFFDBEAFE),
                                backgroundColor: Colors.white,
                                side: BorderSide(
                                  color: selected
                                      ? const Color(0xFF2563EB)
                                      : const Color(0xFFE2E8F0),
                                ),
                                labelStyle: TextStyle(
                                  color: selected
                                      ? const Color(0xFF1D4ED8)
                                      : const Color(0xFF475569),
                                  fontWeight: FontWeight.w600,
                                ),
                                onSelected: (_) {
                                  setState(() {
                                    _selectedType = item;
                                  });
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            _miniToggleChip(
                              label: 'Large capacity',
                              icon: Icons.groups_2_rounded,
                              value: _onlyLargeCapacity,
                              onTap: () {
                                setState(() {
                                  _onlyLargeCapacity = !_onlyLargeCapacity;
                                });
                              },
                            ),
                            const SizedBox(width: 10),
                            _miniToggleChip(
                              label: 'Available only',
                              icon: Icons.bolt_rounded,
                              value: _showOnlyAvailable,
                              onTap: () {
                                setState(() {
                                  _showOnlyAvailable = !_showOnlyAvailable;
                                });
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Text(
                              '${filteredDocs.length} result${filteredDocs.length == 1 ? '' : 's'}',
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            if (_searchQuery.isNotEmpty ||
                                _selectedType != 'All' ||
                                _onlyLargeCapacity ||
                                _showOnlyAvailable)
                              TextButton(
                                onPressed: _clearAllFilters,
                                child: const Text('Clear filters'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (filteredDocs.isEmpty)
                  const SliverToBoxAdapter(
                    child: _NoResultsState(),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    sliver: SliverList.separated(
                      itemCount: filteredDocs.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final doc = filteredDocs[index];
                        final data = doc.data() as Map<String, dynamic>;

                        final resourceId = doc.id;
                        final name = (data['name'] ?? 'Unnamed').toString();
                        final type = (data['type'] ?? 'Unknown').toString();
                        final capacity =
                            int.tryParse((data['capacity'] ?? '0').toString()) ??
                                0;
                        final isAvailable =
                            (data['isAvailable'] ?? true) == true;
                        final location =
                            (data['location'] ?? 'Main Block').toString();

                        final accent = _resourceColor(type);
                        final icon = _resourceIcon(type);

                        return OpenContainer(
                          transitionType:
                              ContainerTransitionType.fadeThrough,
                          transitionDuration:
                              const Duration(milliseconds: 480),
                          openColor: const Color(0xFFF4F7FB),
                          closedColor: Colors.transparent,
                          openElevation: 0,
                          closedElevation: 0,
                          openBuilder: (context, _) => BookingScreen(
                            resourceId: resourceId,
                            resourceName: name,
                          ),
                          closedBuilder: (context, openContainer) {
                            return Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: openContainer,
                                borderRadius: BorderRadius.circular(26),
                                child: Ink(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Colors.white,
                                        Color(0xFFF8FAFC),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    borderRadius: BorderRadius.circular(26),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        blurRadius: 24,
                                        offset: const Offset(0, 10),
                                      ),
                                      BoxShadow(
                                        color: accent.withOpacity(0.07),
                                        blurRadius: 22,
                                        offset: const Offset(0, 8),
                                      ),
                                    ],
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 60,
                                              height: 60,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                gradient: LinearGradient(
                                                  colors: [
                                                    accent.withOpacity(0.18),
                                                    accent.withOpacity(0.07),
                                                  ],
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                ),
                                              ),
                                              child: Icon(
                                                icon,
                                                size: 28,
                                                color: accent,
                                              ),
                                            ),
                                            const SizedBox(width: 14),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          name,
                                                          maxLines: 1,
                                                          overflow:
                                                              TextOverflow.ellipsis,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 18,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            color: Color(
                                                                0xFF0F172A),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      _statusBadge(isAvailable),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Text(
                                                    'Tap to open booking details',
                                                    style: TextStyle(
                                                      color: const Color(
                                                              0xFF64748B)
                                                          .withOpacity(0.95),
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 12),
                                                  Wrap(
                                                    spacing: 8,
                                                    runSpacing: 8,
                                                    children: [
                                                      _infoPill(
                                                        icon: Icons
                                                            .category_rounded,
                                                        label: type,
                                                        color: accent,
                                                      ),
                                                      _infoPill(
                                                        icon: Icons
                                                            .groups_rounded,
                                                        label:
                                                            'Capacity $capacity',
                                                        color: const Color(
                                                            0xFF475569),
                                                      ),
                                                      _infoPill(
                                                        icon:
                                                            Icons.place_rounded,
                                                        label: location,
                                                        color: const Color(
                                                            0xFF0F766E),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: _actionButton(
                                                icon: Icons
                                                    .calendar_month_rounded,
                                                label: 'Book',
                                                background:
                                                    const Color(0xFF2563EB),
                                                foreground: Colors.white,
                                                onTap: openContainer,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: _actionButton(
                                                icon: Icons.tune_rounded,
                                                label: 'Quick View',
                                                background:
                                                    const Color(0xFFF1F5F9),
                                                foreground:
                                                    const Color(0xFF0F172A),
                                                onTap: () {
                                                  _openBookingOptions(
                                                    resourceId: resourceId,
                                                    resourceName: name,
                                                    resourceType: type,
                                                    capacity: capacity,
                                                    isAvailable: isAvailable,
                                                  );
                                                },
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SearchBox extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _SearchBox({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      elevation: 0,
      child: TextField(
        controller: widget.controller,
        onChanged: widget.onChanged,
        style: const TextStyle(
          color: Color(0xFF0F172A),
          fontWeight: FontWeight.w500,
        ),
        cursorColor: const Color(0xFF2563EB),
        decoration: InputDecoration(
          hintText: 'Search resources by name or type',
          hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: Color(0xFF64748B),
          ),
          suffixIcon: widget.controller.text.isNotEmpty
              ? IconButton(
                  onPressed: widget.onClear,
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF64748B),
                  ),
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: const BorderSide(
              color: Color(0xFF2563EB),
              width: 1.4,
            ),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFFF4F7FB),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              _LoadingHeader(),
              SizedBox(height: 16),
              _LoadingCards(),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingHeader extends StatelessWidget {
  const _LoadingHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 180,
          decoration: const BoxDecoration(
            color: Color(0xFFE2E8F0),
            borderRadius: BorderRadius.all(Radius.circular(28)),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _box()),
            SizedBox(width: 12),
            Expanded(child: _box()),
            SizedBox(width: 12),
            Expanded(child: _box()),
          ],
        ),
      ],
    );
  }

  Widget _box() {
    return Container(
      height: 100,
      decoration: const BoxDecoration(
        color: Color(0xFFE2E8F0),
        borderRadius: BorderRadius.all(Radius.circular(22)),
      ),
    );
  }
}

class _LoadingCards extends StatelessWidget {
  const _LoadingCards();

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: ListView.separated(
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: 14),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      height: 12,
                      width: 180,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDF2F7),
                        borderRadius: BorderRadius.circular(8),
                      ),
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

class _ErrorState extends StatelessWidget {
  final Future<void> Function() onRetry;

  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 76,
                  width: 76,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.wifi_off_rounded,
                    color: Color(0xFFDC2626),
                    size: 34,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Unable to load resources',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Check your connection or try again in a moment.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () => onRetry(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NoResultsState extends StatelessWidget {
  const _NoResultsState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          children: [
            Container(
              height: 74,
              width: 74,
              decoration: BoxDecoration(
                color: const Color(0xFFDBEAFE),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 34,
                color: Color(0xFF2563EB),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No matching resources',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Try changing the search term or removing some filters.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF64748B),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}