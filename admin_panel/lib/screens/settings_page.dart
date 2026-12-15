import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/app_settings_service.dart';
import '../services/audit_log_service.dart';
import '../services/notification_service.dart';
import '../utils/text_capitalization_formatters.dart';
import '../utils/admin_responsive.dart';
import '../widgets/butcher_schedule_tab.dart';

class SettingsPage extends StatefulWidget {
  final int initialTab;
  final int navVersion;

  const SettingsPage({super.key, this.initialTab = 0, this.navVersion = 0});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final _settingsService = AppSettingsService.instance;

  // ─── 1. FEES & RATES STATE ───
  String _selectedAnimal = 'hog';
  final TextEditingController _facilityFeeCtrl =
      TextEditingController(text: '60.00');
  final TextEditingController _permitFeeCtrl =
      TextEditingController(text: '60.00');
  final TextEditingController _vetCertFeeCtrl =
      TextEditingController(text: '50.00');
  final TextEditingController _corralFeeCtrl =
      TextEditingController(text: '40.00');
  final TextEditingController _anteMortemCtrl =
      TextEditingController(text: '40.00');
  final TextEditingController _postMortemRateCtrl =
      TextEditingController(text: '5.00');
  final TextEditingController _deliveryVanCtrl =
      TextEditingController(text: '60.00');
  final TextEditingController _additionalFeeCtrl =
      TextEditingController(text: '0.00');
  final TextEditingController _additionalFeeLabelCtrl =
      TextEditingController(text: 'Additional Regulatory Surcharge');
  final TextEditingController _testWeightCtrl =
      TextEditingController(text: '75');

  // ─── 2. SLAUGHTER SCHEDULE & CAPACITY STATE ───
  late List<String> _selectedOperatingDays;
  late TextEditingController _openingTimeCtrl;
  late TextEditingController _closingTimeCtrl;
  late TextEditingController _cutoffTimeCtrl;
  late TextEditingController _maxHeadsCtrl;
  late TextEditingController _maxHogCtrl;
  late TextEditingController _maxCattleCtrl;
  late TextEditingController _maxCarabaoCtrl;
  late TextEditingController _maxGoatCtrl;
  late TextEditingController _maxPoultryCtrl;
  late bool _isFacilityOperational;
  late TextEditingController _noticeMsgCtrl;

  // ─── 3. MY PROFILE STATE ───
  late TextEditingController _profileNameCtrl;
  final TextEditingController _currentPasswordCtrl = TextEditingController();
  final TextEditingController _newPasswordCtrl = TextEditingController();
  final TextEditingController _confirmPasswordCtrl = TextEditingController();
  bool _obscureCurrentPass = true;
  bool _obscureNewPass = true;
  bool _obscureConfirmPass = true;
  bool _isUpdatingPassword = false;

  // ─── 4. APPEARANCE STATE ───
  late TextEditingController _headerTitleCtrl;
  late TextEditingController _headerSubtitleCtrl;
  late String _selectedLogoPath;
  bool _isSavingAppearance = false;

  // ─── 5. CUSTOMER ACCOUNTS STATE ───
  List<Map<String, dynamic>>? _customerAccounts = [];
  DateTime? _globalDocRenewalAt;
  String _globalDocRenewalReason = '';
  List<Map<String, dynamic>> _deletedCustomerAccounts = [];
  bool _loadingCustomers = false;
  String _customerSearchQuery = '';
  String _customerStatusFilter = 'all'; // 'all' | 'active' | 'deactivated' | 'deleted'
  final TextEditingController _customerSearchCtrl = TextEditingController();

  int _currentTabIndex = 0;

  int get _tabCount => 7;
  int get _customersTabIndex => 5;

  @override
  void initState() {
    super.initState();
    _currentTabIndex = widget.initialTab.clamp(0, _tabCount - 1);
    _tabController = TabController(
      length: _tabCount,
      vsync: this,
      initialIndex: _currentTabIndex,
    );
    _tabController.addListener(() {
      if (_tabController.index != _currentTabIndex && !_tabController.indexIsChanging) {
        setState(() {
          _currentTabIndex = _tabController.index;
        });
      }
    });

    // Initialize fee controllers
    final initialSchedule =
        _settingsService.getFeeRatesForAnimal(_selectedAnimal);
    _facilityFeeCtrl.text = initialSchedule.facilityFee.toStringAsFixed(2);
    _permitFeeCtrl.text = initialSchedule.permitToSlaughterFee.toStringAsFixed(2);
    _vetCertFeeCtrl.text = initialSchedule.vetHealthCertFee.toStringAsFixed(2);
    _corralFeeCtrl.text = initialSchedule.corralFee.toStringAsFixed(2);
    _anteMortemCtrl.text = initialSchedule.anteMortemFee.toStringAsFixed(2);
    _postMortemRateCtrl.text = initialSchedule.postMortemRatePerKg.toStringAsFixed(2);
    _deliveryVanCtrl.text = initialSchedule.deliveryVanFee.toStringAsFixed(2);
    _additionalFeeCtrl.text = initialSchedule.additionalFee.toStringAsFixed(2);
    _additionalFeeLabelCtrl.text = initialSchedule.additionalFeeLabel;

    // Reload latest settings from Supabase (fees, staff, schedule, appearance)
    _settingsService.reloadFromSupabase().then((_) {
      if (mounted) {
        _loadAnimalFeeControllers(_selectedAnimal);
        _loadScheduleControllers(_settingsService.scheduleCapacity);
        setState(() {
          _headerTitleCtrl.text = _settingsService.headerTitle;
          _headerSubtitleCtrl.text = _settingsService.headerSubtitle;
          _selectedLogoPath = _settingsService.cityLogoPath;
        });
      }
    });

    // Fetch customer accounts
    _loadCustomerAccounts();

    // Initialize schedule controllers
    final sched = _settingsService.scheduleCapacity;
    _selectedOperatingDays = List.from(sched.operatingDays);
    _openingTimeCtrl = TextEditingController(text: sched.openingTime);
    _closingTimeCtrl = TextEditingController(text: sched.closingTime);
    _cutoffTimeCtrl = TextEditingController(text: sched.cutoffTime);
    _maxHeadsCtrl =
        TextEditingController(text: sched.maxHeadsPerDay.toString());
    _maxHogCtrl = TextEditingController(text: sched.maxHogPerDay.toString());
    _maxCattleCtrl =
        TextEditingController(text: sched.maxCattlePerDay.toString());
    _maxCarabaoCtrl =
        TextEditingController(text: sched.maxCarabaoPerDay.toString());
    _maxGoatCtrl = TextEditingController(text: sched.maxGoatPerDay.toString());
    _maxPoultryCtrl =
        TextEditingController(text: sched.maxPoultryPerDay.toString());
    _isFacilityOperational = sched.isOperational;
    _noticeMsgCtrl = TextEditingController(text: sched.noticeMessage);

    // Initialize profile controller
    _profileNameCtrl =
        TextEditingController(text: _settingsService.profileName);

    // Initialize appearance controllers
    _headerTitleCtrl =
        TextEditingController(text: _settingsService.headerTitle);
    _headerSubtitleCtrl =
        TextEditingController(text: _settingsService.headerSubtitle);
    _selectedLogoPath = _settingsService.cityLogoPath;
  }

  @override
  void didUpdateWidget(SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab ||
        widget.navVersion != oldWidget.navVersion) {
      final target = widget.initialTab.clamp(0, _tabCount - 1);
      if (_currentTabIndex != target) {
        setState(() {
          _currentTabIndex = target;
        });
        _tabController.animateTo(target);
      }
      if (target == _customersTabIndex) {
        _loadCustomerAccounts();
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _customerSearchCtrl.dispose();
    _facilityFeeCtrl.dispose();
    _permitFeeCtrl.dispose();
    _vetCertFeeCtrl.dispose();
    _corralFeeCtrl.dispose();
    _anteMortemCtrl.dispose();
    _postMortemRateCtrl.dispose();
    _deliveryVanCtrl.dispose();
    _additionalFeeCtrl.dispose();
    _additionalFeeLabelCtrl.dispose();
    _testWeightCtrl.dispose();

    _openingTimeCtrl.dispose();
    _closingTimeCtrl.dispose();
    _cutoffTimeCtrl.dispose();
    _maxHeadsCtrl.dispose();
    _maxHogCtrl.dispose();
    _maxCattleCtrl.dispose();
    _maxCarabaoCtrl.dispose();
    _maxGoatCtrl.dispose();
    _maxPoultryCtrl.dispose();
    _noticeMsgCtrl.dispose();

    _profileNameCtrl.dispose();
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();

    _headerTitleCtrl.dispose();
    _headerSubtitleCtrl.dispose();
    super.dispose();
  }

  void _loadAnimalFeeControllers(String animal) {
    setState(() {
      _selectedAnimal = animal;
      final sched = _settingsService.getFeeRatesForAnimal(animal);
      _facilityFeeCtrl.text = sched.facilityFee.toStringAsFixed(2);
      _permitFeeCtrl.text = sched.permitToSlaughterFee.toStringAsFixed(2);
      _vetCertFeeCtrl.text = sched.vetHealthCertFee.toStringAsFixed(2);
      _corralFeeCtrl.text = sched.corralFee.toStringAsFixed(2);
      _anteMortemCtrl.text = sched.anteMortemFee.toStringAsFixed(2);
      _postMortemRateCtrl.text = sched.postMortemRatePerKg.toStringAsFixed(2);
      _deliveryVanCtrl.text = sched.deliveryVanFee.toStringAsFixed(2);
      _additionalFeeCtrl.text = sched.additionalFee.toStringAsFixed(2);
      _additionalFeeLabelCtrl.text = sched.additionalFeeLabel;
    });
  }

  void _loadScheduleControllers(SlaughterScheduleCapacity sched) {
    setState(() {
      _selectedOperatingDays = List.from(sched.operatingDays);
      _openingTimeCtrl.text = sched.openingTime;
      _closingTimeCtrl.text = sched.closingTime;
      _cutoffTimeCtrl.text = sched.cutoffTime;
      _maxHeadsCtrl.text = sched.maxHeadsPerDay.toString();
      _maxHogCtrl.text = sched.maxHogPerDay.toString();
      _maxCattleCtrl.text = sched.maxCattlePerDay.toString();
      _maxCarabaoCtrl.text = sched.maxCarabaoPerDay.toString();
      _maxGoatCtrl.text = sched.maxGoatPerDay.toString();
      _maxPoultryCtrl.text = sched.maxPoultryPerDay.toString();
      _isFacilityOperational = sched.isOperational;
      _noticeMsgCtrl.text = sched.noticeMessage;
    });
  }

  Future<void> _saveCurrentAnimalRates() async {
    final facility = double.tryParse(_facilityFeeCtrl.text) ?? 60.0;
    final permit = double.tryParse(_permitFeeCtrl.text) ?? 60.0;
    final vet = double.tryParse(_vetCertFeeCtrl.text) ?? 50.0;
    final corral = double.tryParse(_corralFeeCtrl.text) ?? 40.0;
    final ante = double.tryParse(_anteMortemCtrl.text) ?? 40.0;
    final post = double.tryParse(_postMortemRateCtrl.text) ?? 5.0;
    final van = double.tryParse(_deliveryVanCtrl.text) ?? 60.0;
    final additional = double.tryParse(_additionalFeeCtrl.text) ?? 0.0;
    final additionalLabel = _additionalFeeLabelCtrl.text.trim().isEmpty
        ? 'Additional Regulatory Surcharge'
        : _additionalFeeLabelCtrl.text.trim();

    final updated = AnimalFeeSchedule(
      animalType: _selectedAnimal,
      facilityFee: facility,
      permitToSlaughterFee: permit,
      vetHealthCertFee: vet,
      corralFee: corral,
      anteMortemFee: ante,
      postMortemRatePerKg: post,
      deliveryVanFee: van,
      additionalFee: additional,
      additionalFeeLabel: additionalLabel,
    );

    try {
      await _settingsService.updateFeeSchedule(updated);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Saved fee schedule for ${_selectedAnimal.toUpperCase()} successfully! Customer mobile app and Cashiering are now synced in real-time.'),
            backgroundColor: const Color(0xFF2D6A4F),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save to cloud: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Hot-reload & role-switch resilience for Flutter Web
    _customerAccounts ??= [];
    final isAdmin = _settingsService.isAdmin;
    final tabCount = _tabCount;
    if (_tabController.length != tabCount) {
      final oldController = _tabController;
      _currentTabIndex = _currentTabIndex.clamp(0, tabCount - 1);
      _tabController = TabController(
        length: tabCount,
        vsync: this,
        initialIndex: _currentTabIndex,
      );
      _tabController.addListener(() {
        if (_tabController.index != _currentTabIndex && !_tabController.indexIsChanging) {
          setState(() {
            _currentTabIndex = _tabController.index;
          });
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => oldController.dispose());
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!isAdmin) {
      return Scaffold(
        backgroundColor: isDark ? const Color(0xFF111615) : const Color(0xFFF8FAFC),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildMyProfileTab(isDark)),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF111615) : const Color(0xFFF8FAFC),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ─── TAB NAVIGATION BAR ───
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF19211F) : Colors.white,
              border: Border(
                bottom: BorderSide(
                  color: isDark ? const Color(0xFF273430) : Colors.grey.shade200,
                  width: 1,
                ),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              onTap: (index) {
                if (_currentTabIndex != index) {
                  setState(() => _currentTabIndex = index);
                }
              },
              labelColor: const Color(0xFF2D6A4F),
              unselectedLabelColor:
                  isDark ? const Color(0xFF94A89E) : const Color(0xFF64748B),
              indicatorColor: const Color(0xFF2D6A4F),
              indicatorWeight: 3,
              labelStyle:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
              tabs: const [
                Tab(icon: Icon(Icons.payments_outlined, size: 20), text: 'Fees & Rates'),
                Tab(icon: Icon(Icons.badge_outlined, size: 20), text: 'Staff Accounts & Roles'),
                Tab(icon: Icon(Icons.schedule_outlined, size: 20), text: 'Schedule & Capacity'),
                Tab(icon: Icon(Icons.person_outline, size: 20), text: 'My Profile'),
                Tab(icon: Icon(Icons.palette_outlined, size: 20), text: 'Appearance'),
                Tab(icon: Icon(Icons.people_outline, size: 20), text: 'Customer Accounts'),
                Tab(icon: Icon(Icons.engineering_outlined, size: 20), text: 'Butchers & Daily Schedule'),
              ],
            ),
          ),

          // ─── TAB CONTENT (Instant zero-lag tab switching) ───
          Expanded(
            child: IndexedStack(
              index: _currentTabIndex.clamp(0, tabCount - 1),
              children: [
                _buildFeesAndRatesTab(isDark),
                _buildStaffRolesTab(isDark),
                _buildScheduleCapacityTab(isDark),
                _buildMyProfileTab(isDark),
                _buildAppearanceTab(isDark),
                _buildCustomerAccountsTab(isDark),
                ButcherScheduleTab(isDark: isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  TAB 1: FEES AND RATES
  // ═══════════════════════════════════════════════════════════
  Widget _buildFeesAndRatesTab(bool isDark) {
    final animalOptions = [
      {'key': 'hog', 'label': 'Hog (Swine)', 'icon': '🐷'},
      {'key': 'cattle', 'label': 'Cattle (Cow)', 'icon': '🐄'},
      {'key': 'carabao', 'label': 'Carabao (Water Buffalo)', 'icon': '🐃'},
      {'key': 'goat', 'label': 'Goat (Caprine)', 'icon': '🐐'},
      {'key': 'sheep', 'label': 'Sheep (Ovine)', 'icon': '🐑'},
    ];

    // Compute preview
    final double testWeight = double.tryParse(_testWeightCtrl.text) ?? 75.0;
    final double facility = double.tryParse(_facilityFeeCtrl.text) ?? 0.0;
    final double permit = double.tryParse(_permitFeeCtrl.text) ?? 0.0;
    final double vet = double.tryParse(_vetCertFeeCtrl.text) ?? 0.0;
    final double corral = double.tryParse(_corralFeeCtrl.text) ?? 0.0;
    final double ante = double.tryParse(_anteMortemCtrl.text) ?? 0.0;
    final double postRate = double.tryParse(_postMortemRateCtrl.text) ?? 0.0;
    final double van = double.tryParse(_deliveryVanCtrl.text) ?? 0.0;
    final double additional = double.tryParse(_additionalFeeCtrl.text) ?? 0.0;
    final String additionalLabel = _additionalFeeLabelCtrl.text.trim().isEmpty
        ? 'Additional Regulatory Surcharge'
        : _additionalFeeLabelCtrl.text.trim();
    final double postMortemTotal = testWeight * postRate;
    final double subtotal = facility + permit + vet + corral + ante + postMortemTotal + additional;
    final double marketTotal = subtotal + van;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Notice
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF2D6A4F).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF2D6A4F).withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Color(0xFF2D6A4F), size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Fee Schedule Integration: All fees configured here are dynamically queried by the Payment & Cashiering module and the customer mobile app. Livestock intakes are calculated based on their registered species and include any administration charges.',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? const Color(0xFFD5E0DA) : const Color(0xFF2D3748),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Animal Selector Pills
          Text(
            'Select Animal Commodity to Configure:',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: animalOptions.map((opt) {
              final isSelected = _selectedAnimal == opt['key'];
              return ChoiceChip(
                labelPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                avatar: Text(opt['icon']!, style: const TextStyle(fontSize: 16)),
                label: Text(
                  opt['label']!,
                  style: TextStyle(
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected
                        ? Colors.white
                        : (isDark ? const Color(0xFFD5E0DA) : const Color(0xFF334155)),
                  ),
                ),
                selected: isSelected,
                selectedColor: const Color(0xFF2D6A4F),
                backgroundColor: isDark ? const Color(0xFF19211F) : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: isSelected
                        ? const Color(0xFF2D6A4F)
                        : (isDark ? const Color(0xFF273430) : Colors.grey.shade300),
                  ),
                ),
                onSelected: (selected) {
                  if (selected) {
                    _loadAnimalFeeControllers(opt['key']!);
                  }
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 24),

          // Responsive 2-Column Layout: Fee Inputs + Live Calculator Preview
          LayoutBuilder(
            builder: (context, constraints) {
              final feeInputsCard = Card(
                color: isDark ? const Color(0xFF19211F) : Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${_selectedAnimal.toUpperCase()} Rates & Tariff',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF1E293B),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              _settingsService.resetFeesToDefaults();
                              _loadAnimalFeeControllers(_selectedAnimal);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Reset fee rates to standard ordinance defaults.'),
                                  backgroundColor: Color(0xFF475569),
                                ),
                              );
                            },
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Reset Defaults'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: isDark ? const Color(0xFF94A89E) : Colors.grey.shade700,
                              side: BorderSide(color: isDark ? const Color(0xFF273430) : Colors.grey.shade300),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Form Grid
                      _buildFeeInputField('Slaughter / Facility Fee', _facilityFeeCtrl,
                          'City operational & slaughter line fee per head', isDark),
                      const SizedBox(height: 14),
                      _buildFeeInputField('Permit to Slaughter Fee', _permitFeeCtrl,
                          'Municipal regulatory slaughter authorization permit', isDark),
                      const SizedBox(height: 14),
                      _buildFeeInputField('Veterinary Health Certificate Fee', _vetCertFeeCtrl,
                          'Official Veterinary issuance & validation fee', isDark),
                      const SizedBox(height: 14),
                      _buildFeeInputField('Corral / Holding Fee', _corralFeeCtrl,
                          'Ante-mortem holding pen stay fee per head', isDark),
                      const SizedBox(height: 14),
                      _buildFeeInputField('Ante-Mortem Examination Fee', _anteMortemCtrl,
                          'Pre-slaughter clinical health examination fee', isDark),
                      const SizedBox(height: 14),
                      _buildFeeInputField('Post-Mortem Rate (₱ per kg Carcass)', _postMortemRateCtrl,
                          'Rate multiplied by actual carcass dressed weight (kg)', isDark),
                      const SizedBox(height: 14),
                      _buildFeeInputField('Delivery Van Fee (Market Distribution)', _deliveryVanCtrl,
                          'Refrigerated delivery dispatch fee (Market request type only)', isDark),
                      const SizedBox(height: 20),

                      // Additional Charges Section
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF111615) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? const Color(0xFF273430) : Colors.grey.shade300,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.add_circle_outline, color: Color(0xFF2D6A4F), size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Additional Administrative Charges (${_selectedAnimal.toUpperCase()})',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'If administration adds any specific charge or surcharge for this livestock, specify the description and amount below.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _buildFeeInputField(
                              'Charge Description / Label',
                              _additionalFeeLabelCtrl,
                              'e.g. Cold Storage Surcharge, Waste Management, Sanitation Fee',
                              isDark,
                              isNumeric: false,
                            ),
                            const SizedBox(height: 12),
                            _buildFeeInputField(
                              'Additional Charge Amount (₱)',
                              _additionalFeeCtrl,
                              'Fee amount added per head (₱0.00 if none)',
                              isDark,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Save Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _saveCurrentAnimalRates,
                          icon: const Icon(Icons.save, size: 18),
                          label: Text('Save ${_selectedAnimal.toUpperCase()} Rates'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2D6A4F),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );

              final previewCard = Card(
                color: isDark ? const Color(0xFF19211F) : Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.calculate_outlined,
                              color: Color(0xFF2D6A4F), size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Live Cashiering Preview',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF1E293B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Test fee calculations in real-time as cashier will see them:',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _testWeightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Sample Carcass Weight (kg)',
                          suffixText: 'kg',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      _buildPreviewRow('Vet Health Certificate', vet, isDark),
                      _buildPreviewRow('Permit to Slaughter', permit, isDark),
                      _buildPreviewRow('Facility Fee', facility, isDark),
                      _buildPreviewRow('Corral Fee', corral, isDark),
                      _buildPreviewRow('Ante-Mortem Fee', ante, isDark),
                      _buildPreviewRow(
                        'Post-Mortem (${testWeight.toStringAsFixed(0)} kg @ ₱${postRate.toStringAsFixed(2)})',
                        postMortemTotal,
                        isDark,
                      ),
                      if (additional > 0)
                        _buildPreviewRow(additionalLabel, additional, isDark),
                      const Divider(),
                      _buildPreviewRow('Barangay Subtotal (Self Pickup)', subtotal, isDark, isBold: true),
                      _buildPreviewRow('Market Delivery Fee', van, isDark),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2D6A4F).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: const Color(0xFF2D6A4F).withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'TOTAL (Market Intake):',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2D6A4F),
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '₱${marketTotal.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2D6A4F),
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );

              if (constraints.maxWidth >= 860) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: feeInputsCard),
                    const SizedBox(width: 20),
                    Expanded(flex: 2, child: previewCard),
                  ],
                );
              }
              return Column(
                children: [
                  feeInputsCard,
                  const SizedBox(height: 16),
                  previewCard,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFeeInputField(
      String label, TextEditingController ctrl, String hint, bool isDark,
      {bool isNumeric = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? const Color(0xFFECF3EE) : const Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          keyboardType: isNumeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          textCapitalization: isNumeric
              ? TextCapitalization.none
              : TextCapitalization.words,
          inputFormatters: isNumeric
              ? null
              : const [WordsCapitalizationFormatter()],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            prefixText: isNumeric ? '₱ ' : null,
            prefixIcon: isNumeric
                ? null
                : const Icon(Icons.label_outline, size: 18, color: Color(0xFF2D6A4F)),
            prefixStyle: TextStyle(
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF1E293B),
            ),
            helperText: hint,
            helperMaxLines: 1,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewRow(String label, double amount, bool isDark,
      {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: isDark ? const Color(0xFFD5E0DA) : const Color(0xFF475569),
              ),
            ),
          ),
          Text(
            '₱${amount.toStringAsFixed(2)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isDark ? Colors.white : const Color(0xFF1E293B),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  TAB 2: STAFF ACCOUNTS AND ROLES
  // ═══════════════════════════════════════════════════════════
  Widget _buildStaffRolesTab(bool isDark) {
    final rolesList = [
      'Admin',
      'Clerk',
      'Inspector',
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Role Simulation / Quick Role Switcher Banner (Admin preview)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF2D6A4F).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF2D6A4F).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.switch_account_outlined,
                    color: Color(0xFF2D6A4F), size: 28),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Active Session Role Switcher (Admin Preview Mode)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Preview how the Dashboard and Sidebar look for Clerk or Inspector. When a Clerk or Inspector logs in with their own credentials, they are locked exclusively to their assigned role.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                DropdownButton<String>(
                  value: rolesList.contains(_settingsService.currentRole)
                      ? _settingsService.currentRole
                      : 'Admin',
                  dropdownColor: isDark ? const Color(0xFF19211F) : Colors.white,
                  items: rolesList.map((r) {
                    return DropdownMenuItem(
                      value: r,
                      child: Text(
                        r,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF1E293B),
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (newRole) {
                    if (newRole != null) {
                      setState(() {
                        _settingsService.setCurrentRole(newRole);
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'Active role switched to "$newRole". Dashboard & sidebar modules updated!'),
                          backgroundColor: const Color(0xFF2D6A4F),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Header with Add Staff Button (responsive wrap on mobile)
          LayoutBuilder(
            builder: (ctx, constraints) {
              final isNarrow = constraints.maxWidth < 680;
              final headerText = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Staff Accounts & Access Permissions',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Provision Admin, Clerk, and Inspector accounts, assign their roles, and set or reset their login passwords.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                    ),
                  ),
                ],
              );
              final addBtn = ElevatedButton.icon(
                onPressed: () => _showAddStaffDialog(isDark),
                icon: const Icon(Icons.person_add, size: 18),
                label: const Text('Add Staff Member'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2D6A4F),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
              );
              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    headerText,
                    const SizedBox(height: 12),
                    addBtn,
                  ],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: headerText),
                  const SizedBox(width: 16),
                  addBtn,
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Staff Accounts Table
          Card(
            color: isDark ? const Color(0xFF19211F) : Colors.white,
            child: Column(
              children: [
                for (int index = 0;
                    index < _settingsService.staffAccounts.length;
                    index++) ...[
                  if (index > 0)
                    Divider(
                      color: isDark
                          ? const Color(0xFF334155)
                          : Colors.grey.shade200,
                      height: 1,
                    ),
                  _buildStaffRow(
                    _settingsService.staffAccounts[index],
                    isDark,
                    rolesList,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Role Permission Matrix Card
          Card(
            color: isDark ? const Color(0xFF19211F) : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Role Access Control Matrix',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Specifies the dedicated dashboard and operational modules visible in the left sidebar for each role:',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildMatrixRow('Admin', 'Full System Access: Executive Dashboard, Staff Account Provisioning, Password Resets, Audit Logs, Reports & All Operational Modules', isDark),
                  _buildMatrixRow('Clerk', 'Clerk Pending-Tasks Dashboard, Receiving & New Requests, Document Verification, Payment & Cashiering, Meat Releasing, My Profile', isDark),
                  _buildMatrixRow('Inspector', 'Inspector Pending-Tasks Dashboard, Slaughter & Inspection (Ante/Post-Mortem & MIC), My Profile', isDark),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _roleColor(String role) {
    switch (StaffAccount.normalizeRole(role)) {
      case 'Admin':
        return const Color(0xFF2D6A4F);
      case 'Clerk':
        return const Color(0xFF7C3AED);
      case 'Inspector':
        return const Color(0xFF2563EB);
      default:
        return Colors.grey.shade700;
    }
  }

  Widget _buildMatrixRow(String role, String access, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 140,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _roleColor(role).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              role,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: _roleColor(role),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              access,
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? const Color(0xFFD5E0DA) : const Color(0xFF334155),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddStaffDialog(bool isDark) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    bool obscurePass = true;
    String selectedRole = 'Clerk';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: isDark ? const Color(0xFF19211F) : Colors.white,
          title: const Text('Add Staff Member'),
          content: SizedBox(
            width: AdminResponsive.dialogWidth(context, 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: const [WordsCapitalizationFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Email Address (Login Username)',
                    prefixIcon: Icon(Icons.email_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passwordCtrl,
                  obscureText: obscurePass,
                  decoration: InputDecoration(
                    labelText: 'Login Password',
                    helperText: 'Used by this staff member to log into their role portal',
                    prefixIcon: const Icon(Icons.lock_outline, size: 18),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscurePass ? Icons.visibility_off : Icons.visibility,
                        size: 18,
                      ),
                      onPressed: () => setDlgState(() => obscurePass = !obscurePass),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  decoration: const InputDecoration(
                    labelText: 'Assigned Role',
                    prefixIcon: Icon(Icons.badge_outlined, size: 18),
                  ),
                  items: [
                    'Admin',
                    'Clerk',
                    'Inspector',
                  ].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                  onChanged: (v) {
                    if (v != null) setDlgState(() => selectedRole = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final email = emailCtrl.text.trim();
                final password = passwordCtrl.text;
                if (name.isEmpty || email.isEmpty || password.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter Full Name, Email Address, and Login Password.'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                  return;
                }

                Navigator.pop(ctx);

                // 1. Provision live Supabase Auth + public.profiles row via Super Admin RPC
                String? generatedUid;
                bool provisionedInDb = false;
                try {
                  final rpcRes = await Supabase.instance.client.rpc(
                    'super_admin_create_staff_account',
                    params: {
                      'p_email': email,
                      'p_password': password,
                      'p_full_name': name,
                      'p_role': selectedRole.toLowerCase(),
                    },
                  );
                  if (rpcRes is Map && rpcRes['id'] != null) {
                    generatedUid = rpcRes['id'].toString();
                    provisionedInDb = true;
                  }
                } catch (rpcErr) {
                  debugPrint('super_admin_create_staff_account RPC note: $rpcErr');
                }

                final newStaff = StaffAccount(
                  id: generatedUid ?? 'staff-${DateTime.now().millisecondsSinceEpoch}',
                  fullName: name,
                  email: email,
                  role: selectedRole,
                  createdAt: DateTime.now(),
                  password: password,
                );

                await _settingsService.addStaffAccount(newStaff);
                if (mounted) {
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        provisionedInDb
                            ? 'Successfully provisioned $name ($selectedRole) in database & auth!'
                            : 'Added $name ($selectedRole) to staff roster (run the latest SQL migration to sync to auth & profiles).',
                      ),
                      backgroundColor: provisionedInDb ? const Color(0xFF2D6A4F) : const Color(0xFFD97706),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2D6A4F),
                foregroundColor: Colors.white,
              ),
              child: const Text('Add Staff'),
            ),
          ],
        ),
      ),
    );
  }

  void _showResetStaffPasswordDialog(StaffAccount staff, bool isDark) {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool obscure = true;
    bool obscureConfirm = true;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: isDark ? const Color(0xFF19211F) : Colors.white,
          title: Text('Set / Reset Password — ${staff.fullName}'),
          content: SizedBox(
            width: AdminResponsive.dialogWidth(context, 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Role Portal: ${StaffAccount.normalizeRole(staff.role)}\nEmail: ${staff.email}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: passCtrl,
                  obscureText: obscure,
                  onChanged: (_) {
                    if (errorMsg != null) setDlgState(() => errorMsg = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'New Login Password',
                    helperText: 'Minimum 6 characters',
                    prefixIcon: const Icon(Icons.key_outlined, size: 18),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure ? Icons.visibility_off : Icons.visibility,
                        size: 18,
                      ),
                      onPressed: () => setDlgState(() => obscure = !obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmCtrl,
                  obscureText: obscureConfirm,
                  onChanged: (_) {
                    if (errorMsg != null) setDlgState(() => errorMsg = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'Confirm New Password',
                    prefixIcon: const Icon(Icons.lock_outline, size: 18),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureConfirm ? Icons.visibility_off : Icons.visibility,
                        size: 18,
                      ),
                      onPressed: () =>
                          setDlgState(() => obscureConfirm = !obscureConfirm),
                    ),
                  ),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final newPass = passCtrl.text.trim();
                final confirmPass = confirmCtrl.text.trim();
                if (newPass.length < 6) {
                  setDlgState(() =>
                      errorMsg = 'Password must be at least 6 characters.');
                  return;
                }
                if (newPass != confirmPass) {
                  setDlgState(() => errorMsg = 'Passwords do not match.');
                  return;
                }
                Navigator.pop(ctx);
                await _settingsService.updateStaffPassword(staff.id, newPass);
                if (mounted) {
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          'Updated login password for ${staff.fullName} (${StaffAccount.normalizeRole(staff.role)}).'),
                      backgroundColor: const Color(0xFF2D6A4F),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2D6A4F),
                foregroundColor: Colors.white,
              ),
              child: const Text('Save Password'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStaffRow(StaffAccount staff, bool isDark, List<String> rolesList) {
    final normalizedStaffRole = StaffAccount.normalizeRole(staff.role);
    final isPrimaryAdminRow =
        staff.email.trim().toLowerCase() == 'tcaaslaughterhouse@gmail.com';
    final isSelfRow =
        staff.email.trim().toLowerCase() == _settingsService.profileEmail.trim().toLowerCase();
    final isProtectedRow = isPrimaryAdminRow || isSelfRow;
    final assignableRoles = List<String>.from(rolesList);
    final isCompact = MediaQuery.sizeOf(context).width < 700;

    final avatarWidget = CircleAvatar(
      radius: 20,
      backgroundColor: staff.isActive
          ? _roleColor(normalizedStaffRole).withValues(alpha: 0.15)
          : Colors.grey.shade300,
      child: Text(
        staff.fullName.isNotEmpty
            ? staff.fullName.substring(0, 1).toUpperCase()
            : 'S',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: staff.isActive
              ? _roleColor(normalizedStaffRole)
              : Colors.grey.shade600,
        ),
      ),
    );

    final nameEmailWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          staff.fullName,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
            color: isDark ? Colors.white : const Color(0xFF1E293B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          staff.email,
          style: TextStyle(
            fontSize: 12,
            color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
          ),
        ),
      ],
    );

    final roleWidget = isProtectedRow
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _roleColor('Admin').withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: _roleColor('Admin').withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shield_outlined,
                    size: 14, color: _roleColor('Admin')),
                const SizedBox(width: 6),
                Text(
                  normalizedStaffRole,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _roleColor('Admin'),
                  ),
                ),
              ],
            ),
          )
        : DropdownButton<String>(
            value: assignableRoles.contains(normalizedStaffRole)
                ? normalizedStaffRole
                : 'Clerk',
            dropdownColor: isDark ? const Color(0xFF19211F) : Colors.white,
            underline: const SizedBox(),
            items: assignableRoles.map((r) {
              return DropdownMenuItem(
                value: r,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _roleColor(r).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    r,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _roleColor(r),
                    ),
                  ),
                ),
              );
            }).toList(),
            onChanged: (newRole) async {
              if (newRole != null) {
                await _settingsService.updateStaffRole(staff.id, newRole);
                if (mounted) setState(() {});
              }
            },
          );

    final statusToggleWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          staff.isActive ? 'Active' : 'Inactive',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: staff.isActive ? const Color(0xFF16A34A) : Colors.grey,
          ),
        ),
        Switch(
          value: staff.isActive,
          activeThumbColor: const Color(0xFF2D6A4F),
          onChanged: isProtectedRow
              ? null
              : (_) async {
                  await _settingsService.toggleStaffStatus(staff.id);
                  if (mounted) setState(() {});
                },
        ),
      ],
    );

    final keyButton = IconButton(
      icon: const Icon(Icons.key_outlined, color: Color(0xFF2D6A4F), size: 20),
      tooltip: 'Set / Reset Login Password',
      onPressed: () => _showResetStaffPasswordDialog(staff, isDark),
    );

    final deleteOrLockWidget = isProtectedRow
        ? Tooltip(
            message: isPrimaryAdminRow
                ? 'Protected primary Admin account'
                : 'Currently signed-in Admin account',
            child: const Padding(
              padding: EdgeInsets.all(8.0),
              child: Icon(Icons.lock_outline, color: Colors.grey, size: 18),
            ),
          )
        : IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
            tooltip: 'Permanently Delete Staff Account',
            onPressed: () async {
              final staffName = staff.fullName;
              final staffEmail = staff.email;
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  title: const Row(
                    children: [
                      Icon(Icons.delete_forever_outlined, color: Colors.redAccent),
                      SizedBox(width: 8),
                      Text('Delete Staff Account?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  content: Text(
                    'This will permanently remove $staffName ($staffEmail) from the staff roster and delete their account from the Supabase database (profiles & auth). Historical slaughterhouse records will be preserved.',
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Delete Permanently'),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              final deletedDb = await _settingsService.deleteStaffAccount(staff.id);
              if (!mounted) return;
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    deletedDb
                        ? 'Permanently deleted $staffName from staff roster and database.'
                        : 'Removed $staffName from staff roster (database auth cleanup skipped or RPC not yet installed).',
                  ),
                  backgroundColor: deletedDb ? const Color(0xFF2D6A4F) : const Color(0xFFD97706),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          );

    if (isCompact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                avatarWidget,
                const SizedBox(width: 12),
                Expanded(child: nameEmailWidget),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                roleWidget,
                statusToggleWidget,
                keyButton,
                deleteOrLockWidget,
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          avatarWidget,
          const SizedBox(width: 16),
          Expanded(flex: 3, child: nameEmailWidget),
          Expanded(
            flex: 3,
            child: Align(alignment: Alignment.centerLeft, child: roleWidget),
          ),
          statusToggleWidget,
          const SizedBox(width: 4),
          keyButton,
          deleteOrLockWidget,
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  TAB 3: SLAUGHTER SCHEDULE & CAPACITY
  // ═══════════════════════════════════════════════════════════
  Widget _buildScheduleCapacityTab(bool isDark) {
    final daysOfWeek = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Operational Status Card
          Card(
            color: isDark ? const Color(0xFF19211F) : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(
                    _isFacilityOperational
                        ? Icons.check_circle
                        : Icons.warning_amber_rounded,
                    color: _isFacilityOperational
                        ? const Color(0xFF16A34A)
                        : Colors.orange,
                    size: 32,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isFacilityOperational
                              ? 'Facility Status: OPEN FOR OPERATIONS'
                              : 'Facility Status: TEMPORARILY SUSPENDED / HOLIDAY',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: _isFacilityOperational
                                ? const Color(0xFF16A34A)
                                : Colors.orange,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Controls whether customer intakes and mobile submissions are actively accepted.',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _isFacilityOperational,
                    activeThumbColor: const Color(0xFF2D6A4F),
                    onChanged: (v) => setState(() => _isFacilityOperational = v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Operating Days Selector
          Card(
            color: isDark ? const Color(0xFF19211F) : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Slaughterhouse Operating Days',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Select days of the week when slaughter intake and processing occur:',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: daysOfWeek.map((day) {
                      final isSelected = _selectedOperatingDays.contains(day);
                      return FilterChip(
                        label: Text(day),
                        selected: isSelected,
                        selectedColor: const Color(0xFF2D6A4F),
                        labelStyle: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : (isDark ? const Color(0xFFD5E0DA) : const Color(0xFF334155)),
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        ),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedOperatingDays.add(day);
                            } else {
                              _selectedOperatingDays.remove(day);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Operating Hours & Cutoff Times
          Card(
            color: isDark ? const Color(0xFF19211F) : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Operating Hours & Intake Cutoff Time',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _openingTimeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Facility Opening Time (24h or AM/PM)',
                            hintText: '05:00',
                            prefixIcon: Icon(Icons.access_time),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextField(
                          controller: _closingTimeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Facility Closing Time',
                            hintText: '17:00',
                            prefixIcon: Icon(Icons.access_time),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextField(
                          controller: _cutoffTimeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Request Cutoff Time',
                            hintText: '15:00',
                            helperText: 'Intakes after this are queued next day',
                            prefixIcon: Icon(Icons.timer_outlined),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Daily Capacity Limits (Total + Per Animal)
          Card(
            color: isDark ? const Color(0xFF19211F) : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Daily Handling Capacity Limit (Total Heads per Day)',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _maxHeadsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Total Maximum Heads / Day',
                      helperText: 'Unified daily handling capacity across all livestock species (default: 300 heads).',
                      prefixIcon: Icon(Icons.inventory_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _noticeMsgCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: const [SentencesCapitalizationFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Public Advisory / Schedule Notice Message',
                      hintText: 'Standard operating hours active.',
                      prefixIcon: Icon(Icons.announcement_outlined),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Save Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                final newSched = SlaughterScheduleCapacity(
                  operatingDays: _selectedOperatingDays,
                  openingTime: _openingTimeCtrl.text.trim(),
                  closingTime: _closingTimeCtrl.text.trim(),
                  cutoffTime: _cutoffTimeCtrl.text.trim(),
                  maxHeadsPerDay: int.tryParse(_maxHeadsCtrl.text) ?? 100,
                  maxHogPerDay: int.tryParse(_maxHogCtrl.text) ?? 60,
                  maxCattlePerDay: int.tryParse(_maxCattleCtrl.text) ?? 20,
                  maxCarabaoPerDay: int.tryParse(_maxCarabaoCtrl.text) ?? 10,
                  maxGoatPerDay: int.tryParse(_maxGoatCtrl.text) ?? 10,
                  maxPoultryPerDay: int.tryParse(_maxPoultryCtrl.text) ?? 50,
                  isOperational: _isFacilityOperational,
                  noticeMessage: _noticeMsgCtrl.text.trim(),
                );
                try {
                  await _settingsService.updateScheduleCapacity(newSched);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Saved schedule and capacity settings successfully! Synced to cloud database.'),
                        backgroundColor: Color(0xFF2D6A4F),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Failed to save schedule to cloud: $e'),
                        backgroundColor: Colors.red.shade700,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.save, size: 18),
              label: const Text('Save Operating Schedule & Capacity'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2D6A4F),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════
  //  TAB 4: MY PROFILE
  // ═══════════════════════════════════════════════════════════
  Widget _buildMyProfileTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Profile Details Card
          Card(
            color: isDark ? const Color(0xFF19211F) : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Profile Information',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      // Profile Avatar with change option
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 40,
                            backgroundColor: const Color(0xFF2D6A4F).withValues(alpha: 0.15),
                            backgroundImage: _settingsService.profilePhotoUrl != null
                                ? NetworkImage(_settingsService.profilePhotoUrl!)
                                : null,
                            child: _settingsService.profilePhotoUrl == null
                                ? const Icon(Icons.person,
                                    size: 44, color: Color(0xFF2D6A4F))
                                : null,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: InkWell(
                              onTap: () => _showChangePhotoDialog(isDark),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF2D6A4F),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.camera_alt,
                                    color: Colors.white, size: 16),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _settingsService.profileName,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : const Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _settingsService.profileEmail,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2D6A4F).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Role: ${_settingsService.currentRole}',
                                style: const TextStyle(
                                  color: Color(0xFF2D6A4F),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 16),

                  // Edit Name Field
                  TextField(
                    controller: _profileNameCtrl,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: const [WordsCapitalizationFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Full Legal Name',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () {
                      final newName = _profileNameCtrl.text.trim();
                      if (newName.isNotEmpty) {
                        _settingsService.updateProfileName(newName);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Profile name updated successfully!'),
                            backgroundColor: Color(0xFF2D6A4F),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.save, size: 18),
                    label: const Text('Save Profile Name'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2D6A4F),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Change Password Card — Admin ONLY (Clerk/Inspector passwords are managed by Admin)
          if (_settingsService.isAdmin)
            Card(
              color: isDark ? const Color(0xFF19211F) : Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.lock_outline, color: Color(0xFF2D6A4F), size: 22),
                        const SizedBox(width: 10),
                        Text(
                          'Change Password',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2D6A4F).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF2D6A4F).withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.account_circle, size: 20, color: Color(0xFF2D6A4F)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Authenticated User: ${_settingsService.profileEmail}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isDark ? const Color(0xFFD5E0DA) : const Color(0xFF334155),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _currentPasswordCtrl,
                      obscureText: _obscureCurrentPass,
                      decoration: InputDecoration(
                        labelText: 'Current / Existing Password',
                        helperText: 'Required: Enter your existing password to verify ownership',
                        prefixIcon: const Icon(Icons.key_outlined),
                        suffixIcon: IconButton(
                          icon: Icon(_obscureCurrentPass
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () =>
                              setState(() => _obscureCurrentPass = !_obscureCurrentPass),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _newPasswordCtrl,
                      obscureText: _obscureNewPass,
                      decoration: InputDecoration(
                        labelText: 'New Password',
                        helperText: 'Must be at least 6 characters',
                        prefixIcon: const Icon(Icons.lock_reset),
                        suffixIcon: IconButton(
                          icon: Icon(_obscureNewPass
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () =>
                              setState(() => _obscureNewPass = !_obscureNewPass),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _confirmPasswordCtrl,
                      obscureText: _obscureConfirmPass,
                      decoration: InputDecoration(
                        labelText: 'Confirm New Password',
                        helperText: 'Re-enter your new password to confirm',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscureConfirmPass
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () => setState(
                              () => _obscureConfirmPass = !_obscureConfirmPass),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: _isUpdatingPassword ? null : _handleChangePassword,
                      icon: _isUpdatingPassword
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.key, size: 18),
                      label: Text(_isUpdatingPassword
                          ? 'Updating...'
                          : 'Update Account Password'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2D6A4F),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF19211F) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? const Color(0xFF273430) : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.admin_panel_settings_outlined, color: Color(0xFF2D6A4F), size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Staff password changes are managed exclusively by the Admin. Please contact your Admin if you need your password updated.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: isDark ? const Color(0xFFD5E0DA) : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _showChangePhotoDialog(bool isDark) {
    final urlCtrl = TextEditingController(text: _settingsService.profilePhotoUrl ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF19211F) : Colors.white,
        title: const Text('Update Profile Photo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter image URL or select from default officer avatars:'),
            const SizedBox(height: 14),
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(
                labelText: 'Image / Photo URL',
                hintText: 'https://...',
                prefixIcon: Icon(Icons.link),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.clear, size: 16),
                  label: const Text('Remove Photo'),
                  onPressed: () {
                    _settingsService.updateProfilePhoto(null);
                    Navigator.pop(ctx);
                    setState(() {});
                  },
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final url = urlCtrl.text.trim();
              if (url.isNotEmpty) {
                _settingsService.updateProfilePhoto(url);
                setState(() {});
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save Photo'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleChangePassword() async {
    final currentPass = _currentPasswordCtrl.text;
    final newPass = _newPasswordCtrl.text;
    final confirmPass = _confirmPasswordCtrl.text;

    if (currentPass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your current (existing) password.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (newPass.isEmpty || confirmPass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill out all new password fields.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (newPass.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New password must be at least 6 characters.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (newPass == currentPass) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New password must be different from your existing password.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    if (newPass != confirmPass) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New passwords do not match.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isUpdatingPassword = true);

    try {
      await _settingsService.changePassword(
        currentPassword: currentPass,
        newPassword: newPass,
      );
      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      _confirmPasswordCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Password updated successfully! Please use your new password next time you log in.'),
            backgroundColor: Color(0xFF2D6A4F),
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      final errorMsg = e
          .toString()
          .replaceAll('Exception: ', '')
          .replaceAll('AuthException: ', '');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update password: $errorMsg'),
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdatingPassword = false);
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  TAB 5: APPEARANCE
  // ═══════════════════════════════════════════════════════════
  Widget _buildAppearanceTab(bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Theme Mode Switcher Card
          Card(
            color: isDark ? const Color(0xFF19211F) : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Color Theme Mode',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Select light or dark interface theme for the administration console:',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      // Light Mode Card
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            _settingsService.setThemeMode(ThemeMode.light);
                            setState(() {});
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: !isDark
                                    ? const Color(0xFF2D6A4F)
                                    : Colors.grey.shade300,
                                width: !isDark ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.light_mode,
                                  color: !isDark
                                      ? const Color(0xFF2D6A4F)
                                      : Colors.grey.shade600,
                                  size: 26,
                                ),
                                const SizedBox(width: 14),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Light Theme',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: !isDark
                                            ? const Color(0xFF2D6A4F)
                                            : Colors.black87,
                                      ),
                                    ),
                                    Text(
                                      'Clean crisp government styling',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Dark Mode Card
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            _settingsService.setThemeMode(ThemeMode.dark);
                            setState(() {});
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF111615),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF34D399)
                                    : const Color(0xFF273430),
                                width: isDark ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.dark_mode,
                                  color: isDark
                                      ? const Color(0xFF34D399)
                                      : const Color(0xFF94A89E),
                                  size: 26,
                                ),
                                const SizedBox(width: 14),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Soft Forest Dark',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: isDark
                                            ? const Color(0xFF34D399)
                                            : const Color(0xFFECF3EE),
                                      ),
                                    ),
                                    const Text(
                                      'Warm charcoal paired with emerald accents',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF94A89E),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // City Logo & Header Customization Card
          Card(
            color: isDark ? const Color(0xFF19211F) : Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Header Branding & City Logo',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Customize the logo and title text displayed on the top sidebar of the application:',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark ? const Color(0xFF94A89E) : Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Header Text Inputs
                  TextField(
                    controller: _headerTitleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Header Title Text (Main Bold Line)',
                      hintText: 'TC "AA" Slaughterhouse',
                      prefixIcon: Icon(Icons.title),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _headerSubtitleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Header Subtitle Text (Top Line)',
                      hintText: 'CITY OF TABACO, ALBAY',
                      prefixIcon: Icon(Icons.subtitles_outlined),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Logo Selection
                  Text(
                    'Select City Logo Asset:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      // Logo 1
                      InkWell(
                        onTap: () =>
                            setState(() => _selectedLogoPath = 'assets/images/logo1.png'),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _selectedLogoPath == 'assets/images/logo1.png'
                                  ? const Color(0xFF2D6A4F)
                                  : Colors.grey.shade300,
                              width: _selectedLogoPath == 'assets/images/logo1.png'
                                  ? 2
                                  : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Image.asset('assets/images/logo1.png',
                                  width: 50, height: 50),
                              const SizedBox(height: 6),
                              const Text('Official Seal',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Logo 2
                      InkWell(
                        onTap: () =>
                            setState(() => _selectedLogoPath = 'assets/images/logo2.png'),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _selectedLogoPath == 'assets/images/logo2.png'
                                  ? const Color(0xFF2D6A4F)
                                  : Colors.grey.shade300,
                              width: _selectedLogoPath == 'assets/images/logo2.png'
                                  ? 2
                                  : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Image.asset('assets/images/logo2.png',
                                  width: 50, height: 50),
                              const SizedBox(height: 6),
                              const Text('Alt Badge',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Actions
                  Wrap(
                    spacing: 14,
                    runSpacing: 10,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _isSavingAppearance
                            ? null
                            : () async {
                                setState(() => _isSavingAppearance = true);
                                final savedToCloud =
                                    await _settingsService.updateAppearance(
                                  headerTitle: _headerTitleCtrl.text.trim(),
                                  headerSubtitle: _headerSubtitleCtrl.text.trim(),
                                  cityLogoPath: _selectedLogoPath,
                                );
                                if (!mounted) return;
                                setState(() => _isSavingAppearance = false);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      savedToCloud
                                          ? 'Appearance updated and synced!'
                                          : 'Saved locally, but could not sync to server. Please check your connection or permissions.',
                                    ),
                                    backgroundColor: savedToCloud
                                        ? const Color(0xFF2D6A4F)
                                        : const Color(0xFFD97706),
                                  ),
                                );
                              },
                        icon: _isSavingAppearance
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save, size: 18),
                        label: Text(
                          _isSavingAppearance
                              ? 'Saving...'
                              : 'Save Appearance Settings',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2D6A4F),
                          foregroundColor: Colors.white,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _isSavingAppearance
                            ? null
                            : () async {
                                setState(() => _isSavingAppearance = true);
                                final savedToCloud =
                                    await _settingsService.resetAppearance();
                                if (!mounted) return;
                                setState(() {
                                  _isSavingAppearance = false;
                                  _headerTitleCtrl.text =
                                      _settingsService.headerTitle;
                                  _headerSubtitleCtrl.text =
                                      _settingsService.headerSubtitle;
                                  _selectedLogoPath =
                                      _settingsService.cityLogoPath;
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      savedToCloud
                                          ? 'Appearance reset to defaults and synced.'
                                          : 'Reset locally, but could not sync to server.',
                                    ),
                                    backgroundColor: savedToCloud
                                        ? const Color(0xFF475569)
                                        : const Color(0xFFD97706),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.refresh, size: 18),
                        label: const Text('Reset Defaults'),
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

  // ═══════════════════════════════════════════════════════════
  //  5. CUSTOMER ACCOUNTS TAB (Registered Mobile Users)
  // ═══════════════════════════════════════════════════════════
  Future<void> _loadCustomerAccounts() async {
    if (mounted) setState(() => _loadingCustomers = true);
    try {
      final client = Supabase.instance.client;
      final profilesData = await client
          .from('profiles')
          .select()
          .order('created_at', ascending: false);

      const staffRoles = {'admin', 'inspector', 'cashier', 'clerk', 'staff'};
      final customers = <Map<String, dynamic>>[];

      // Also fetch request counts, cancellations, penalties & latest barangay/market per user
      final Map<String, Map<String, dynamic>> reqStats = {};
      try {
        final reqs = await client
            .from('requests')
            .select('id, user_id, request_type, status, cancellation_reason, cancelled_at, anti_mortem_response, anti_mortem_response_at, livestock_type, preferred_date, created_at, municipality, barangay, market_name, market_stall_number, marking, customer_marking')
            .order('created_at', ascending: false);
        for (final r in List<Map<String, dynamic>>.from(reqs)) {
          final uid = r['user_id']?.toString() ?? '';
          if (uid.isEmpty) continue;
          final entry = reqStats.putIfAbsent(uid, () => {
            'count': 0,
            'cancelled_count': 0,
            'penalty_count': 0,
            'penalty_history': <Map<String, dynamic>>[],
          });
          entry['count'] = (entry['count'] as int) + 1;
          entry['request_type'] ??= r['request_type'];
          entry['municipality'] ??= r['municipality'];
          entry['barangay'] ??= r['barangay'];
          entry['market_name'] ??= r['market_name'];
          entry['stall_number'] ??= r['market_stall_number'];
          entry['marking_tag'] ??= r['marking'] ?? r['customer_marking'];

          final st = (r['status'] ?? '').toString().trim().toLowerCase();
          final amResp = (r['anti_mortem_response'] ?? '').toString().trim().toLowerCase();
          final isLatePenalty = amResp == 'accept_penalty';
          final cReason = (r['cancellation_reason'] ?? '').toString().trim();

          if (st == 'cancelled') {
            entry['cancelled_count'] = (entry['cancelled_count'] as int) + 1;
          }
          if (isLatePenalty) {
            entry['penalty_count'] = (entry['penalty_count'] as int) + 1;
          }
          if (st == 'cancelled' || isLatePenalty) {
            (entry['penalty_history'] as List<Map<String, dynamic>>).add({
              'id': r['id'],
              'status': st,
              'is_late_penalty': isLatePenalty,
              'cancellation_reason': cReason,
              'cancelled_at': r['cancelled_at'],
              'anti_mortem_response_at': r['anti_mortem_response_at'],
              'livestock_type': r['livestock_type'],
              'preferred_date': r['preferred_date'],
              'created_at': r['created_at'],
            });
          }
        }
      } catch (e) {
        debugPrint('Error loading customer request stats: $e');
      }

      for (final p in List<Map<String, dynamic>>.from(profilesData)) {
        final role = (p['role'] ?? '').toString().toLowerCase().trim();
        if (staffRoles.contains(role)) continue;
        final uid = p['id']?.toString() ?? '';
        final stats = reqStats[uid];
        customers.add({
          ...p,
          '_request_count': stats?['count'] ?? 0,
          '_cancelled_count': stats?['cancelled_count'] ?? 0,
          '_penalty_count': stats?['penalty_count'] ?? 0,
          '_penalty_history': stats?['penalty_history'] ?? <Map<String, dynamic>>[],
          '_req_type': stats?['request_type'],
          '_req_barangay': stats?['barangay'],
          '_req_market': stats?['market_name'],
          '_req_stall': stats?['stall_number'],
          '_req_marking': stats?['marking_tag'],
        });
      }

      List<Map<String, dynamic>> deletedArchive = [];
      try {
        final delData = await client
            .from('deleted_customer_accounts')
            .select()
            .isFilter('restored_at', null)
            .order('deleted_at', ascending: false);
        deletedArchive = List<Map<String, dynamic>>.from(delData);
      } catch (e) {
        debugPrint('Deleted customer archive query notice: $e');
      }

      DateTime? globalRenewalAt;
      String globalRenewalReason = '';
      try {
        final docReqRow = await client
            .from('system_settings')
            .select('value')
            .eq('key', 'document_requirements')
            .maybeSingle();
        final val = docReqRow?['value'];
        if (val is Map) {
          final rawAt = val['renewal_mandated_at']?.toString().trim();
          if (rawAt != null && rawAt.isNotEmpty) {
            globalRenewalAt = DateTime.tryParse(rawAt)?.toLocal();
          }
          globalRenewalReason = (val['renewal_reason'] ?? '').toString().trim();
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _customerAccounts = customers;
          _deletedCustomerAccounts = deletedArchive;
          _globalDocRenewalAt = globalRenewalAt;
          _globalDocRenewalReason = globalRenewalReason;
          _loadingCustomers = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading customer accounts: $e');
      if (mounted) setState(() => _loadingCustomers = false);
    }
  }

  String _resolveDealerRoleLabel(Map<String, dynamic> c) {
    final confirmed = c['role_confirmed'] == true;
    final cat = (c['dealer_category'] ?? c['_req_type'] ?? '').toString().toLowerCase().trim();
    if (!confirmed && c['_req_type'] == null) {
      return 'Role Not Selected Yet';
    }
    if (cat == 'market') return 'Market Dealer';
    if (cat == 'barangay') return 'Barangay Dealer';
    return 'Role Not Selected Yet';
  }

  String _resolveDealerLocation(Map<String, dynamic> c) {
    final market = (c['market_name'] ?? c['_req_market'] ?? '').toString().trim();
    final stall = (c['stall_number'] ?? c['_req_stall'] ?? '').toString().trim();
    final brgy = (c['barangay'] ?? c['_req_barangay'] ?? '').toString().trim();
    final addr = (c['address'] ?? '').toString().trim();
    if (market.isNotEmpty) {
      return stall.isNotEmpty ? '$market (Stall $stall)' : market;
    }
    if (brgy.isNotEmpty) return brgy;
    if (addr.isNotEmpty) return addr;
    return 'No location provided yet';
  }

  Future<void> _issueCustomerWarning(Map<String, dynamic> customer) async {
    final id = customer['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final name = (customer['display_name'] ?? customer['phone'] ?? customer['email'] ?? 'this customer').toString();
    final currentWarnings = (customer['warning_count'] as num?)?.toInt() ?? 0;

    final reasonCtrl = TextEditingController();
    final presets = [
      'Repeated booking no-show / cancellation',
      'Unpaid fees or overdue meat pickup',
      'Incomplete or invalid ownership documents',
      'Violation of slaughterhouse facility guidelines',
    ];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 22),
              const SizedBox(width: 8),
              Expanded(child: Text('Issue Account Warning — $name', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Step 1 of 2 (Warning): Send an official warning notifying $name that their account will be deactivated if the issue persists. Clicking Deactivate a 2nd time will deactivate the account.',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: presets.map((p) {
                    return ActionChip(
                      label: Text(p, style: const TextStyle(fontSize: 11)),
                      backgroundColor: const Color(0xFFFFFBEB),
                      side: const BorderSide(color: Color(0xFFFDE68A)),
                      onPressed: () => setDlgState(() => reasonCtrl.text = p),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Warning Reason (sent to customer)',
                    hintText: 'Explain the issue clearly so the customer can correct it...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706), foregroundColor: Colors.white),
              onPressed: () {
                if (reasonCtrl.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter a warning reason.'), backgroundColor: Colors.orange),
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              icon: const Icon(Icons.notification_important_outlined, size: 16),
              label: const Text('Send Warning'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    final warningReason = reasonCtrl.text.trim();
    final newCount = currentWarnings + 1;

    try {
      final client = Supabase.instance.client;
      await client.from('profiles').update({
        'warning_count': newCount,
        'last_warning_at': DateTime.now().toUtc().toIso8601String(),
        'last_warning_reason': warningReason,
      }).eq('id', id);

      await NotificationService.sendNotificationSafely(
        client,
        userId: id,
        title: 'Official Account Warning (#$newCount)',
        message: 'Notice from Tabaco City Slaughterhouse Admin: $warningReason. Please address this issue promptly — your account may be deactivated if the issue persists.',
        type: 'account_warning',
        data: {'warning_count': newCount, 'reason': warningReason},
      );

      await AuditLogService.instance.log(
        action: 'customer_warned',
        module: 'Settings',
        targetId: id,
        targetRef: (customer['phone'] ?? customer['email'] ?? name).toString(),
        details: {'customer_name': name, 'warning_count': newCount, 'reason': warningReason},
      );

      await _loadCustomerAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Warning #$newCount sent to $name. Deactivation is now unlocked if the issue persists.'),
            backgroundColor: const Color(0xFFD97706),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to issue warning: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _toggleCustomerActive(Map<String, dynamic> customer) async {
    final id = customer['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final currentlyActive = customer['is_active'] != false;
    final name = (customer['display_name'] ?? customer['phone'] ?? customer['email'] ?? 'this customer').toString();
    final warningCount = (customer['warning_count'] as num?)?.toInt() ?? 0;

    // Merged 2-step Deactivate flow: 1st click sends an official warning; 2nd click deactivates the account.
    if (currentlyActive && warningCount < 1) {
      await _issueCustomerWarning(customer);
      return;
    }

    String? reason;
    if (currentlyActive) {
      final lastWarnReason = (customer['last_warning_reason'] ?? '').toString().trim();
      final reasonCtrl = TextEditingController(
        text: lastWarnReason.isNotEmpty ? lastWarnReason : 'Issue persisted after official warning',
      );
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Deactivate $name?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This account has $warningCount prior warning(s). Deactivating blocks this customer from logging in or submitting new slaughter requests.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Deactivation Reason (shown to customer)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706), foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Deactivate'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      reason = reasonCtrl.text.trim().isEmpty ? 'Deactivated by Admin' : reasonCtrl.text.trim();
    }

    try {
      final client = Supabase.instance.client;
      await client.from('profiles').update({
        'is_active': !currentlyActive,
        'deactivated_at': currentlyActive ? DateTime.now().toUtc().toIso8601String() : null,
        'deactivation_reason': currentlyActive ? reason : null,
      }).eq('id', id);

      await NotificationService.sendNotificationSafely(
        client,
        userId: id,
        title: currentlyActive ? 'Account Deactivated' : 'Account Reactivated',
        message: currentlyActive
            ? 'Your account has been deactivated by the Slaughterhouse Admin ($reason). Please contact the office if you wish to appeal.'
            : 'Your account has been reactivated by the Slaughterhouse Admin. You may now submit slaughter requests again.',
        type: currentlyActive ? 'account_deactivated' : 'account_reactivated',
      );

      await AuditLogService.instance.log(
        action: currentlyActive ? 'customer_deactivated' : 'customer_reactivated',
        module: 'Settings',
        targetId: id,
        targetRef: (customer['phone'] ?? customer['email'] ?? name).toString(),
        details: {'customer_name': name, 'reason': ?reason},
      );

      await _loadCustomerAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(currentlyActive
                ? '$name has been deactivated.'
                : '$name has been reactivated.'),
            backgroundColor: currentlyActive ? const Color(0xFFD97706) : const Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _deleteCustomerAccount(Map<String, dynamic> customer) async {
    final id = customer['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final name = (customer['display_name'] ?? customer['phone'] ?? customer['email'] ?? 'this customer').toString();
    final reasonCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Archive & Delete Customer Account?'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Remove $name from active accounts and move their record to the Deleted Accounts Archive? Their login will be blocked, and you can restore the account later if they submit a valid request.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Deletion Reason (required)',
                  hintText: 'e.g., Duplicate account, user request, unresolved violation...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
            onPressed: () {
              if (reasonCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a deletion reason.'), backgroundColor: Colors.orange),
                );
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('Archive & Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final deletionReason = reasonCtrl.text.trim();
    final deletedBy = _settingsService.profileName.isNotEmpty ? _settingsService.profileName : 'Admin';

    try {
      final client = Supabase.instance.client;
      try {
        await client.rpc(
          'admin_archive_and_delete_customer',
          params: {
            'target_user_id': id,
            'p_deletion_reason': deletionReason,
            'p_deleted_by': deletedBy,
          },
        );
      } catch (rpcErr) {
        debugPrint('admin_archive_and_delete_customer RPC fallback: $rpcErr');
        await client.from('deleted_customer_accounts').insert({
          'original_user_id': id,
          'display_name': customer['display_name'],
          'email': customer['email'],
          'phone': customer['phone'],
          'role': customer['role'] ?? 'customer',
          'dealer_category': customer['dealer_category'],
          'municipality': customer['municipality'],
          'barangay': customer['barangay'],
          'market_name': customer['market_name'],
          'stall_number': customer['stall_number'],
          'address': customer['address'],
          'warning_count': customer['warning_count'] ?? 0,
          'last_warning_reason': customer['last_warning_reason'],
          'profile_snapshot': customer,
          'deletion_reason': deletionReason,
          'deleted_by': deletedBy,
        });
        await client.from('profiles').delete().eq('id', id);
      }

      await AuditLogService.instance.log(
        action: 'customer_archived_deleted',
        module: 'Settings',
        targetId: id,
        targetRef: (customer['phone'] ?? customer['email'] ?? name).toString(),
        details: {'customer_name': name, 'deletion_reason': deletionReason},
      );

      await _loadCustomerAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$name moved to Deleted Accounts Archive (restorable anytime).'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to archive & delete customer: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _restoreDeletedCustomer(Map<String, dynamic> archived) async {
    final archiveId = archived['id']?.toString() ?? '';
    final originalUserId = archived['original_user_id']?.toString() ?? '';
    if (archiveId.isEmpty) return;
    final name = (archived['display_name'] ?? archived['phone'] ?? archived['email'] ?? 'this customer').toString();
    final reasonCtrl = TextEditingController(text: 'Valid restoration request verified by Admin');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            const Icon(Icons.restore_rounded, color: Color(0xFF16A34A), size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text('Restore $name?', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reinstate $name back to Active Customer Accounts? Their profile and login access will be restored.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Restoration Reason',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.restore_rounded, size: 16),
            label: const Text('Restore Account'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final restoreReason = reasonCtrl.text.trim().isEmpty ? 'Restored by Admin' : reasonCtrl.text.trim();
    final restoredBy = _settingsService.profileName.isNotEmpty ? _settingsService.profileName : 'Admin';

    try {
      final client = Supabase.instance.client;
      await client.rpc(
        'admin_restore_deleted_customer',
        params: {
          'p_archive_id': archiveId,
          'p_restoration_reason': restoreReason,
          'p_restored_by': restoredBy,
        },
      );

      if (originalUserId.isNotEmpty) {
        await NotificationService.sendNotificationSafely(
          client,
          userId: originalUserId,
          title: 'Account Restored',
          message: 'Your Tabaco City Slaughterhouse account has been reinstated by the Admin ($restoreReason). Welcome back!',
          type: 'account_restored',
        );
      }

      await AuditLogService.instance.log(
        action: 'customer_restored',
        module: 'Settings',
        targetId: originalUserId,
        targetRef: (archived['phone'] ?? archived['email'] ?? name).toString(),
        details: {'customer_name': name, 'restoration_reason': restoreReason},
      );

      await _loadCustomerAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$name has been restored to Active Customer Accounts.'),
            backgroundColor: const Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to restore account: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _requireCustomerDocRenewal(Map<String, dynamic> customer) async {
    final uid = customer['id']?.toString();
    if (uid == null || uid.isEmpty) return;
    final name = (customer['display_name'] ?? 'Customer').toString().trim();
    final isMarket = _resolveDealerRoleLabel(customer).toLowerCase().contains('market');
    final docName = isMarket ? 'Business Permit' : 'Barangay Certificate';
    final reasonCtrl = TextEditingController(
      text: 'Please upload an updated copy of your $docName before your next booking.',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.update_rounded, color: Color(0xFFD97706)),
            const SizedBox(width: 8),
            Expanded(child: Text('Require $docName Renewal')),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Customer: $name\n\nThis will require the customer to upload a fresh $docName on their next slaughter booking and route it through Document Verification once.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Reason / Instruction for Customer',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              foregroundColor: Colors.white,
            ),
            child: const Text('Require Renewal'),
          ),
        ],
      ),
    );

    final reason = reasonCtrl.text.trim().isNotEmpty
        ? reasonCtrl.text.trim()
        : 'Please upload an updated copy of your $docName.';
    reasonCtrl.dispose();
    if (confirmed != true) return;

    try {
      await AppSettingsService.instance.ensureAdminAuthSession();
      final client = Supabase.instance.client;
      await client.from('profiles').update({
        'role_doc_renewal_required': true,
        'role_doc_renewal_reason': reason,
        'documents_verified': false,
        'documents_verified_at': null,
      }).eq('id', uid);

      await NotificationService.sendNotificationSafely(
        client,
        userId: uid,
        title: '$docName Renewal Required',
        message: reason,
        type: 'doc_renewal_required',
      );

      AuditLogService.instance.log(
        action: 'customer_doc_renewal_mandated',
        module: 'Settings',
        targetId: uid,
        targetRef: name,
        details: {'document': docName, 'reason': reason},
      );

      await _loadCustomerAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$name is now required to renew their $docName on their next booking.'),
            backgroundColor: const Color(0xFFD97706),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to mandate renewal: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _mandateGlobalDocRenewal() async {
    final reasonCtrl = TextEditingController(
      text: _globalDocRenewalReason.isNotEmpty
          ? _globalDocRenewalReason
          : 'Annual permit renewal / updated LGU document requirements. Please upload your latest Barangay Certificate or Business Permit.',
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.campaign_outlined, color: Color(0xFFD97706)),
            SizedBox(width: 8),
            Expanded(child: Text('Mandate Global Document Renewal')),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'All registered customers whose Barangay Certificate or Business Permit was uploaded before now will be required to upload an updated copy once before their next booking.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notice / Requirement Reason',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              foregroundColor: Colors.white,
            ),
            child: const Text('Mandate for All Customers'),
          ),
        ],
      ),
    );

    final reason = reasonCtrl.text.trim().isNotEmpty
        ? reasonCtrl.text.trim()
        : 'Updated document requirements mandated by Admin.';
    reasonCtrl.dispose();
    if (confirmed != true) return;

    try {
      await AppSettingsService.instance.ensureAdminAuthSession();
      final client = Supabase.instance.client;
      final nowIso = DateTime.now().toUtc().toIso8601String();
      await client.from('system_settings').upsert({
        'key': 'document_requirements',
        'value': {
          'renewal_mandated_at': nowIso,
          'renewal_reason': reason,
          'mandated_by': _settingsService.profileName.isNotEmpty ? _settingsService.profileName : 'Admin',
        },
      });

      AuditLogService.instance.log(
        action: 'global_doc_renewal_mandated',
        module: 'Settings',
        targetRef: 'All Customers',
        details: {'renewal_mandated_at': nowIso, 'reason': reason},
      );

      await _loadCustomerAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Global Role Document renewal mandate is now active.'),
            backgroundColor: Color(0xFFD97706),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to set global mandate: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _clearGlobalDocRenewal() async {
    try {
      await AppSettingsService.instance.ensureAdminAuthSession();
      await Supabase.instance.client.from('system_settings').upsert({
        'key': 'document_requirements',
        'value': {
          'renewal_mandated_at': null,
          'renewal_reason': '',
        },
      });
      await _loadCustomerAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Global document renewal mandate cleared.'),
            backgroundColor: Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to clear mandate: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildCustomerAccountsTab(bool isDark) {
    final all = _customerAccounts ?? <Map<String, dynamic>>[];
    final activeCount = all.where((c) => c['is_active'] != false).length;
    final deactivatedCount = all.length - activeCount;

    final filtered = all.where((c) {
      final isActive = c['is_active'] != false;
      if (_customerStatusFilter == 'active' && !isActive) return false;
      if (_customerStatusFilter == 'deactivated' && isActive) return false;
      if (_customerSearchQuery.isNotEmpty) {
        final q = _customerSearchQuery.toLowerCase();
        final name = (c['display_name'] ?? '').toString().toLowerCase();
        final email = (c['email'] ?? '').toString().toLowerCase();
        final phone = (c['phone'] ?? '').toString().toLowerCase();
        final addr = _resolveDealerLocation(c).toLowerCase();
        final role = _resolveDealerRoleLabel(c).toLowerCase();
        if (!name.contains(q) && !email.contains(q) && !phone.contains(q) && !addr.contains(q) && !role.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    final cardBg = isDark ? const Color(0xFF19211F) : Colors.white;
    final borderCol = isDark ? const Color(0xFF273430) : const Color(0xFFE2E8F0);
    final textCol = isDark ? Colors.white : const Color(0xFF0F172A);
    final subCol = isDark ? const Color(0xFF94A89E) : const Color(0xFF64748B);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Registered Mobile Customers',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: textCol),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Monitor newly signed-up mobile app users, their selected dealer role & location, and deactivate or remove accounts.',
                      style: TextStyle(fontSize: 13, color: subCol),
                    ),
                  ],
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _mandateGlobalDocRenewal,
                    icon: const Icon(Icons.campaign_outlined, size: 17),
                    label: const Text('Mandate Global Doc Renewal'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFD97706),
                      side: const BorderSide(color: Color(0xFFF59E0B)),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _loadingCustomers ? null : _loadCustomerAccounts,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Refresh'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_globalDocRenewalAt != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF2B2214) : const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Active Global Renewal Mandate (${DateFormat('MMM d, yyyy • h:mm a').format(_globalDocRenewalAt!)}): $_globalDocRenewalReason',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _clearGlobalDocRenewal,
                    child: const Text('Clear', style: TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _customerStatChip('Total Registered', all.length.toString(), const Color(0xFF0284C7), cardBg, borderCol, textCol, subCol),
              _customerStatChip('Active Accounts', activeCount.toString(), const Color(0xFF16A34A), cardBg, borderCol, textCol, subCol),
              _customerStatChip('Deactivated', deactivatedCount.toString(), const Color(0xFFD97706), cardBg, borderCol, textCol, subCol),
              _customerStatChip('Deleted Archive', _deletedCustomerAccounts.length.toString(), const Color(0xFFDC2626), cardBg, borderCol, textCol, subCol),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: TextField(
                  controller: _customerSearchCtrl,
                  onChanged: (v) => setState(() => _customerSearchQuery = v.trim()),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search by name, phone, email, barangay/market, or role...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    filled: true,
                    fillColor: cardBg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderCol)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: borderCol)),
                  ),
                ),
              ),
              Builder(
                builder: (context) {
                  final screenW = MediaQuery.sizeOf(context).width;
                  final segWidth = screenW < 480 ? ((screenW - 44) / 4).clamp(72.0, 108.0) : 108.0;
                  return SegmentedButton<String>(
                    showSelectedIcon: false,
                    style: ButtonStyle(
                      fixedSize: WidgetStatePropertyAll(Size(segWidth, 40)),
                      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4)),
                      textStyle: WidgetStatePropertyAll(
                        TextStyle(fontSize: screenW < 480 ? 11.5 : 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    segments: [
                      const ButtonSegment(value: 'all', label: Text('All', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      const ButtonSegment(value: 'active', label: Text('Active', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      const ButtonSegment(value: 'deactivated', label: Text('Deactivated', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ButtonSegment(
                        value: 'deleted',
                        label: Text('Deleted (${_deletedCustomerAccounts.length})', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                    selected: {_customerStatusFilter},
                    onSelectionChanged: (s) => setState(() => _customerStatusFilter = s.first),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loadingCustomers)
            const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
          else if (_customerStatusFilter == 'deleted') ...[
            Builder(
              builder: (_) {
                final delFiltered = _deletedCustomerAccounts.where((d) {
                  if (_customerSearchQuery.isEmpty) return true;
                  final q = _customerSearchQuery.toLowerCase();
                  final name = (d['display_name'] ?? '').toString().toLowerCase();
                  final email = (d['email'] ?? '').toString().toLowerCase();
                  final phone = (d['phone'] ?? '').toString().toLowerCase();
                  final reason = (d['deletion_reason'] ?? '').toString().toLowerCase();
                  return name.contains(q) || email.contains(q) || phone.contains(q) || reason.contains(q);
                }).toList();

                if (delFiltered.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: borderCol)),
                    child: Center(
                      child: Text(
                        _deletedCustomerAccounts.isEmpty
                            ? 'No deleted customer accounts in the archive.'
                            : 'No archived accounts match your search.',
                        style: TextStyle(color: subCol, fontSize: 14),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: delFiltered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final d = delFiltered[index];
                    final name = (d['display_name'] ?? '').toString().trim().isNotEmpty
                        ? d['display_name'].toString()
                        : 'Unnamed Customer';
                    final contact = [
                      if ((d['phone'] ?? '').toString().trim().isNotEmpty) d['phone'].toString().trim(),
                      if ((d['email'] ?? '').toString().trim().isNotEmpty) d['email'].toString().trim(),
                    ].join(' • ');
                    final delReason = (d['deletion_reason'] ?? 'Deleted by Admin').toString();
                    final delBy = (d['deleted_by'] ?? 'Admin').toString();
                    final delDt = DateTime.tryParse((d['deleted_at'] ?? '').toString())?.toLocal();
                    final delDateStr = delDt != null ? DateFormat('MMM d, yyyy • h:mm a').format(delDt) : '—';

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CircleAvatar(
                            radius: 22,
                            backgroundColor: Color(0xFFFEE2E2),
                            child: Icon(Icons.archive_outlined, color: Color(0xFFDC2626)),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textCol)),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(6)),
                                      child: const Text('Deleted (Archived)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFDC2626))),
                                    ),
                                  ],
                                ),
                                if (contact.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(contact, style: TextStyle(fontSize: 12.5, color: subCol)),
                                ],
                                const SizedBox(height: 4),
                                Text('Deleted on $delDateStr by $delBy', style: TextStyle(fontSize: 12, color: subCol)),
                                const SizedBox(height: 4),
                                Text('Reason: $delReason', style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () => _restoreDeletedCustomer(d),
                            icon: const Icon(Icons.restore_rounded, size: 16),
                            label: const Text('Restore Account'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ] else if (filtered.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: borderCol)),
              child: Center(
                child: Text(
                  all.isEmpty ? 'No mobile customers registered yet.' : 'No customers match your search/filter.',
                  style: TextStyle(color: subCol, fontSize: 14),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final c = filtered[index];
                final isActive = c['is_active'] != false;
                final name = (c['display_name'] ?? '').toString().trim().isNotEmpty
                    ? c['display_name'].toString()
                    : 'Unnamed Customer';
                final contact = [
                  if ((c['phone'] ?? '').toString().trim().isNotEmpty) c['phone'].toString().trim(),
                  if ((c['email'] ?? '').toString().trim().isNotEmpty) c['email'].toString().trim(),
                ].join(' • ');
                final roleLabel = _resolveDealerRoleLabel(c);
                final location = _resolveDealerLocation(c);
                final reqCount = (c['_request_count'] as int?) ?? 0;
                final cancelledCount = (c['_cancelled_count'] as int?) ?? 0;
                final penaltyCount = (c['_penalty_count'] as int?) ?? 0;
                final reason = (c['deactivation_reason'] ?? '').toString().trim();
                final warnCount = (c['warning_count'] as num?)?.toInt() ?? 0;
                final lastWarnReason = (c['last_warning_reason'] ?? '').toString().trim();
                final totalPenaltyIncidents = penaltyCount + cancelledCount + warnCount;

                final isCompactCard = MediaQuery.sizeOf(context).width < 760;
                final avatarWidget = CircleAvatar(
                  radius: 22,
                  backgroundColor: isActive ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                  child: Icon(
                    isActive ? Icons.person_outline : Icons.block,
                    color: isActive ? const Color(0xFF16A34A) : const Color(0xFFD97706),
                  ),
                );
                final infoColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: textCol)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: roleLabel == 'Role Not Selected Yet'
                                ? const Color(0xFFF1F5F9)
                                : const Color(0xFFE0F2FE),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            roleLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: roleLabel == 'Role Not Selected Yet'
                                  ? const Color(0xFF64748B)
                                  : const Color(0xFF0369A1),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isActive ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isActive ? 'Active' : 'Deactivated',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isActive ? const Color(0xFF15803D) : const Color(0xFFB45309),
                            ),
                          ),
                        ),
                        if (warnCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF7ED),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFFDBA74)),
                            ),
                            child: Text(
                              '$warnCount ${warnCount == 1 ? 'Warning' : 'Warnings'}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFC2410C)),
                            ),
                          ),
                        if (cancelledCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFFCA5A5)),
                            ),
                            child: Text(
                              '$cancelledCount ${cancelledCount == 1 ? 'Cancellation' : 'Cancellations'}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFB91C1C)),
                            ),
                          ),
                        if (penaltyCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFFEF4444)),
                            ),
                            child: Text(
                              '$penaltyCount Late/No-Show ${penaltyCount == 1 ? 'Penalty' : 'Penalties'}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFDC2626)),
                            ),
                          ),
                        if (totalPenaltyIncidents == 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              '0 Penalties',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (contact.isNotEmpty)
                      Text(contact, style: TextStyle(fontSize: 12.5, color: subCol)),
                    const SizedBox(height: 4),
                    Text(
                      'Location: $location  •  Requests: $reqCount',
                      style: TextStyle(fontSize: 12, color: subCol),
                    ),
                    if (warnCount > 0 && lastWarnReason.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Last warning: $lastWarnReason',
                        style: const TextStyle(fontSize: 12, color: Color(0xFFC2410C), fontWeight: FontWeight.w600),
                      ),
                    ],
                    if (!isActive && reason.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Deactivation reason: $reason',
                        style: const TextStyle(fontSize: 12, color: Color(0xFFD97706), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                );
                final hasRoleDoc = (c['role_document_url'] ?? '').toString().trim().isNotEmpty;
                final actionsWrap = Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _showCustomerPenaltyHistoryDialog(c, isDark),
                      icon: Icon(
                        Icons.gavel_rounded,
                        size: 16,
                        color: totalPenaltyIncidents > 0 ? const Color(0xFFB91C1C) : const Color(0xFF64748B),
                      ),
                      label: Text(
                        totalPenaltyIncidents > 0
                            ? 'Penalties ($totalPenaltyIncidents)'
                            : 'Penalty History',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: totalPenaltyIncidents > 0
                            ? const Color(0xFFB91C1C)
                            : const Color(0xFF475569),
                        side: BorderSide(
                          color: totalPenaltyIncidents > 0
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFCBD5E1),
                        ),
                      ),
                    ),
                    _CustomerActionsDropdown(
                      isDark: isDark,
                      borderColor: borderCol,
                      textColor: textCol,
                      subColor: subCol,
                      hasRoleDoc: hasRoleDoc,
                      isActive: isActive,
                      renewalPending: c['role_doc_renewal_required'] == true,
                      onSelected: (action) {
                        if (action == 'view_doc') {
                          _showCustomerDocumentDialog(
                            name,
                            roleLabel,
                            c['role_document_url'].toString().trim(),
                          );
                        } else if (action == 'require_renewal') {
                          _requireCustomerDocRenewal(c);
                        } else if (action == 'toggle_active') {
                          _toggleCustomerActive(c);
                        } else if (action == 'delete') {
                          _deleteCustomerAccount(c);
                        }
                      },
                    ),
                  ],
                );

                return Container(
                  padding: EdgeInsets.all(isCompactCard ? 14 : 16),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isActive ? borderCol : const Color(0xFFF59E0B).withValues(alpha: 0.6)),
                  ),
                  child: isCompactCard
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                avatarWidget,
                                const SizedBox(width: 12),
                                Expanded(child: infoColumn),
                              ],
                            ),
                            const SizedBox(height: 12),
                            actionsWrap,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            avatarWidget,
                            const SizedBox(width: 14),
                            Expanded(child: infoColumn),
                            const SizedBox(width: 12),
                            actionsWrap,
                          ],
                        ),
                );
              },
            ),
        ],
      ),
    );
  }

  void _showCustomerDocumentDialog(String name, String roleLabel, String docUrl) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$name — $roleLabel Document'),
        content: SizedBox(
          width: AdminResponsive.dialogWidth(context, 480),
          child: SingleChildScrollView(
            child: Image.network(
              docUrl,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => SelectableText('Document URL:\n$docUrl'),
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
  }

  void _showCustomerPenaltyHistoryDialog(Map<String, dynamic> c, bool isDark) {
    final name = (c['display_name'] ?? 'Customer').toString().trim();
    final cancelledCount = (c['_cancelled_count'] as int?) ?? 0;
    final penaltyCount = (c['_penalty_count'] as int?) ?? 0;
    final warnCount = (c['warning_count'] as num?)?.toInt() ?? 0;
    final lastWarnReason = (c['last_warning_reason'] ?? '').toString().trim();
    final history = List<Map<String, dynamic>>.from(
      (c['_penalty_history'] as List?) ?? const [],
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF19211F) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            const Icon(Icons.gavel_rounded, color: Color(0xFFB91C1C), size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Penalty & Cancellation Summary — $name',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: AdminResponsive.dialogWidth(context, 540),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _customerStatChip(
                      'Cancelled Schedules',
                      '$cancelledCount',
                      cancelledCount > 0 ? const Color(0xFFB91C1C) : const Color(0xFF16A34A),
                      isDark ? const Color(0xFF1E2926) : const Color(0xFFF8FAFC),
                      isDark ? const Color(0xFF2D3A36) : const Color(0xFFE2E8F0),
                      isDark ? Colors.white : const Color(0xFF0F172A),
                      isDark ? const Color(0xFF94A89E) : const Color(0xFF64748B),
                    ),
                    _customerStatChip(
                      'Late / No-Show Penalties',
                      '$penaltyCount',
                      penaltyCount > 0 ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                      isDark ? const Color(0xFF1E2926) : const Color(0xFFF8FAFC),
                      isDark ? const Color(0xFF2D3A36) : const Color(0xFFE2E8F0),
                      isDark ? Colors.white : const Color(0xFF0F172A),
                      isDark ? const Color(0xFF94A89E) : const Color(0xFF64748B),
                    ),
                    _customerStatChip(
                      'Admin Warnings',
                      '$warnCount',
                      warnCount > 0 ? const Color(0xFFD97706) : const Color(0xFF16A34A),
                      isDark ? const Color(0xFF1E2926) : const Color(0xFFF8FAFC),
                      isDark ? const Color(0xFF2D3A36) : const Color(0xFFE2E8F0),
                      isDark ? Colors.white : const Color(0xFF0F172A),
                      isDark ? const Color(0xFF94A89E) : const Color(0xFF64748B),
                    ),
                  ],
                ),
                if (warnCount > 0 && lastWarnReason.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFDBA74)),
                    ),
                    child: Text(
                      'Latest Admin Warning: $lastWarnReason',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFC2410C),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Cancellation & Penalty Log (${history.length} ${history.length == 1 ? 'record' : 'records'})',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 8),
                if (history.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E2926) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: isDark ? const Color(0xFF2D3A36) : const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      'This customer has a clean record with no cancelled schedules or penalty incidents.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? const Color(0xFF94A89E) : const Color(0xFF64748B),
                      ),
                    ),
                  )
                else
                  ...history.map((item) {
                    final idStr = (item['id'] ?? '').toString().padLeft(3, '0');
                    final refLabel = 'MI-${DateTime.now().year}-$idStr';
                    final isCancelled = item['status'] == 'cancelled';
                    final isLatePenalty = item['is_late_penalty'] == true;
                    final cReason = (item['cancellation_reason'] ?? '').toString().trim();
                    final livestock = (item['livestock_type'] ?? 'Livestock').toString();
                    final schedRaw = (item['preferred_date'] ?? '').toString().trim();
                    final dtRaw = (item['cancelled_at'] ?? item['anti_mortem_response_at'] ?? item['created_at'] ?? '').toString();
                    final dt = DateTime.tryParse(dtRaw)?.toLocal();
                    final dtStr = dt != null ? DateFormat('MMM d, yyyy • h:mm a').format(dt) : '—';

                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF241B1B) : const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '$refLabel • $livestock',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF991B1B),
                                ),
                              ),
                              if (isLatePenalty)
                                const Text(
                                  'Late / No-Show Penalty',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFDC2626),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${isCancelled ? 'Cancelled' : 'Penalized'} on $dtStr${schedRaw.isNotEmpty ? ' • Scheduled: $schedRaw' : ''}',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                          ),
                          if (isCancelled) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Reason: ${cReason.isNotEmpty ? cReason : 'No reason provided'}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF7F1D1D),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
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
  }

  Widget _customerStatChip(String label, String value, Color accent, Color bg, Color border, Color textCol, Color subCol) {
    return Container(
      width: 180,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: subCol, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: accent)),
        ],
      ),
    );
  }

}

class _CustomerActionsDropdown extends StatefulWidget {
  final bool isDark;
  final Color borderColor;
  final Color textColor;
  final Color subColor;
  final bool hasRoleDoc;
  final bool isActive;
  final bool renewalPending;
  final ValueChanged<String> onSelected;

  const _CustomerActionsDropdown({
    required this.isDark,
    required this.borderColor,
    required this.textColor,
    required this.subColor,
    required this.hasRoleDoc,
    required this.isActive,
    required this.renewalPending,
    required this.onSelected,
  });

  @override
  State<_CustomerActionsDropdown> createState() => _CustomerActionsDropdownState();
}

class _CustomerActionsDropdownState extends State<_CustomerActionsDropdown>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _overlayController = OverlayPortalController();
  final LayerLink _layerLink = LayerLink();
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _turnsAnim;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      reverseDuration: const Duration(milliseconds: 140),
    );
    final curved = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _fadeAnim = curved;
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -0.08),
      end: Offset.zero,
    ).animate(curved);
    _scaleAnim = Tween<double>(begin: 0.96, end: 1.0).animate(curved);
    _turnsAnim = Tween<double>(begin: 0.0, end: 0.5).animate(curved);
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    if (_isOpen) {
      _closeMenu();
    } else {
      setState(() => _isOpen = true);
      _overlayController.show();
      _animController.forward();
    }
  }

  Future<void> _closeMenu() async {
    if (!_isOpen) return;
    setState(() => _isOpen = false);
    await _animController.reverse();
    if (mounted && !_isOpen && _overlayController.isShowing) {
      _overlayController.hide();
    }
  }

  void _handleSelect(String value) {
    _closeMenu();
    widget.onSelected(value);
  }

  Widget _buildMenuRow({
    required String value,
    required IconData icon,
    required Color iconColor,
    required String label,
    Color? labelColor,
  }) {
    return InkWell(
      onTap: () => _handleSelect(value),
      borderRadius: BorderRadius.circular(8),
      hoverColor: widget.isDark
          ? Colors.white.withValues(alpha: 0.06)
          : const Color(0xFFF1F5F9),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 17, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: labelColor ?? widget.textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final menuBg = widget.isDark ? const Color(0xFF1E2926) : Colors.white;
    final menuBorder = widget.isDark ? const Color(0xFF2D3E38) : const Color(0xFFE2E8F0);
    final activeBorder = const Color(0xFF16A34A);

    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _overlayController,
        overlayChildBuilder: (overlayCtx) {
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _closeMenu,
                ),
              ),
              CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomRight,
                followerAnchor: Alignment.topRight,
                offset: const Offset(0, 6),
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: SlideTransition(
                    position: _slideAnim,
                    child: ScaleTransition(
                      scale: _scaleAnim,
                      alignment: Alignment.topRight,
                      child: Material(
                        color: Colors.transparent,
                        child: Container(
                          width: 215,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: menuBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: menuBorder),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: widget.isDark ? 0.35 : 0.12),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (widget.hasRoleDoc)
                                _buildMenuRow(
                                  value: 'view_doc',
                                  icon: Icons.description_outlined,
                                  iconColor: const Color(0xFF0284C7),
                                  label: 'View Document',
                                ),
                              if (widget.isActive)
                                _buildMenuRow(
                                  value: 'require_renewal',
                                  icon: Icons.update_rounded,
                                  iconColor: const Color(0xFFD97706),
                                  label: widget.renewalPending ? 'Renewal Pending' : 'Require Renewal',
                                ),
                              if (widget.hasRoleDoc || widget.isActive)
                                Divider(height: 10, thickness: 1, color: menuBorder),
                              _buildMenuRow(
                                value: 'toggle_active',
                                icon: widget.isActive
                                    ? Icons.pause_circle_outline
                                    : Icons.check_circle_outline,
                                iconColor: widget.isActive
                                    ? const Color(0xFFD97706)
                                    : const Color(0xFF16A34A),
                                label: widget.isActive ? 'Deactivate Account' : 'Reactivate Account',
                                labelColor: widget.isActive
                                    ? const Color(0xFFD97706)
                                    : const Color(0xFF16A34A),
                              ),
                              _buildMenuRow(
                                value: 'delete',
                                icon: Icons.delete_outline,
                                iconColor: const Color(0xFFDC2626),
                                label: 'Delete Account',
                                labelColor: const Color(0xFFDC2626),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _toggleMenu,
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: _isOpen
                    ? (widget.isDark ? const Color(0xFF1B3328) : const Color(0xFFF0FDF4))
                    : (widget.isDark ? const Color(0xFF222E2A) : const Color(0xFFF8FAFC)),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _isOpen ? activeBorder : widget.borderColor,
                  width: _isOpen ? 1.4 : 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Actions',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _isOpen ? activeBorder : widget.textColor,
                    ),
                  ),
                  const SizedBox(width: 4),
                  RotationTransition(
                    turns: _turnsAnim,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: _isOpen ? activeBorder : widget.subColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
