import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/payslip.dart';
import 'payroll_providers.dart';

/// Month names for the month picker.
final _monthNames = DateFormat.MMMM().dateSymbols.MONTHS;

/// Payslip list screen.
///
/// Employees see their own history.  HR admins additionally see an
/// "All Employees" tab with a month/year selector.
///
/// Desktop: payslips render as a DataTable inside a card.
/// Mobile:  payslips render as a ListView of cards.
class PayslipListScreen extends ConsumerStatefulWidget {
  const PayslipListScreen({super.key});

  @override
  ConsumerState<PayslipListScreen> createState() =>
      _PayslipListScreenState();
}

class _PayslipListScreenState extends ConsumerState<PayslipListScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  int _selectedMonth = DateTime.now().month;
  int _selectedYear  = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user    = ref.watch(currentUserProvider);
    final isAdmin = user?.canViewCompensation ?? false;

    if (!isAdmin) {
      return _MyPayslipsView();
    }

    return Column(
      children: [
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: TabBar(
            controller: _tabs,
            tabs: const [
              Tab(text: 'My Payslips'),
              Tab(text: 'All Employees'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _MyPayslipsView(),
              _AdminPayslipsView(
                month: _selectedMonth,
                year:  _selectedYear,
                onMonthYearChanged: (m, y) => setState(() {
                  _selectedMonth = m;
                  _selectedYear  = y;
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── My Payslips view ─────────────────────────────────────────────────────────

class _MyPayslipsView extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payslips = ref.watch(myPayslipsProvider);
    return payslips.when(
      loading: () => const LoadingShimmer(),
      error:   (e, _) => ErrorView(
        message:  e is Failure ? e.message : 'Failed to load payslips.',
        onRetry:  () => ref.invalidate(myPayslipsProvider),
      ),
      data: (list) => list.isEmpty
          ? const EmptyStateView(title: 'No payslips generated yet.')
          : _PayslipsBody(payslips: list),
    );
  }
}

// ── Admin "all employees" view ─────────────────────────────────────────────

class _AdminPayslipsView extends ConsumerWidget {
  const _AdminPayslipsView({
    required this.month,
    required this.year,
    required this.onMonthYearChanged,
  });

  final int month;
  final int year;
  final void Function(int, int) onMonthYearChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ym       = (year: year, month: month);
    final payslips = ref.watch(allPayslipsProvider(ym));

    return Column(
      children: [
        _MonthYearPicker(
          month:     month,
          year:      year,
          onChanged: onMonthYearChanged,
        ),
        Expanded(
          child: payslips.when(
            loading: () => const LoadingShimmer(),
            error:   (e, _) => ErrorView(
              message:  e is Failure ? e.message : 'Failed to load payslips.',
              onRetry:  () => ref.invalidate(allPayslipsProvider(ym)),
            ),
            data: (list) => list.isEmpty
                ? const EmptyStateView(title: 'No payslips for this period.')
                : _PayslipsBody(payslips: list),
          ),
        ),
      ],
    );
  }
}

// ── Payslips body — responsive ───────────────────────────────────────────────

class _PayslipsBody extends StatelessWidget {
  const _PayslipsBody({required this.payslips});
  final List<Payslip> payslips;

  @override
  Widget build(BuildContext context) {
    if (context.isDesktop) {
      return SingleChildScrollView(
        padding: responsivePadding(context),
        child: ContentConstraint(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: _PayslipTable(payslips: payslips),
              ),
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: payslips.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) => _PayslipCard(payslip: payslips[i]),
    );
  }
}

// ── Desktop DataTable ────────────────────────────────────────────────────────

class _PayslipTable extends StatelessWidget {
  const _PayslipTable({required this.payslips});
  final List<Payslip> payslips;

  @override
  Widget build(BuildContext context) {
    return DataTable(
      sortAscending: false,
      columns: const [
        DataColumn(label: Text('EMPLOYEE')),
        DataColumn(label: Text('PERIOD')),
        DataColumn(label: Text('GROSS'), numeric: true),
        DataColumn(label: Text('NET'), numeric: true),
        DataColumn(label: Text('STATUS')),
        DataColumn(label: Text('')),
      ],
      rows: payslips.map((p) {
        final fmt = NumberFormat.currency(symbol: '${p.salaryStructure.currency} ');
        final period = DateFormat.yMMM()
            .format(DateTime(p.year, p.month));
        return DataRow(cells: [
          DataCell(Text(p.employeeName)),
          DataCell(Text(period)),
          DataCell(Text(fmt.format(p.salaryStructure.grossSalary))),
          DataCell(
            Text(
              fmt.format(p.salaryStructure.netSalary),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          DataCell(_StatusChip(payslip: p)),
          DataCell(
            IconButton(
              tooltip: 'View details',
              icon: const Icon(Icons.open_in_new, size: 18),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PayslipDetailScreen(payslip: p),
                ),
              ),
            ),
          ),
        ]);
      }).toList(),
    );
  }
}

// ── Mobile card ───────────────────────────────────────────────────────────────

class _PayslipCard extends StatelessWidget {
  const _PayslipCard({required this.payslip});
  final Payslip payslip;

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(
        symbol: '${payslip.salaryStructure.currency} ');
    final period = DateFormat.yMMMM()
        .format(DateTime(payslip.year, payslip.month));
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PayslipDetailScreen(payslip: payslip),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.receipt_long,
                    color: colorScheme.onPrimaryContainer, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(period,
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      'Net: ${fmt.format(payslip.salaryStructure.netSalary)}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (payslip.employeeName.isNotEmpty)
                      Text(
                        payslip.employeeName,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              _StatusChip(payslip: payslip),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.payslip});
  final Payslip payslip;

  @override
  Widget build(BuildContext context) {
    final color =
        payslip.isFinalized ? const Color(0xFF10B981) : Colors.orange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color:        color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        payslip.status,
        style: TextStyle(
          color:      color,
          fontSize:   12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Month/year picker row ─────────────────────────────────────────────────────

class _MonthYearPicker extends StatelessWidget {
  const _MonthYearPicker({
    required this.month,
    required this.year,
    required this.onChanged,
  });

  final int month;
  final int year;
  final void Function(int, int) onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<int>(
              initialValue: month,
              decoration: const InputDecoration(
                labelText: 'Month',
                isDense:   true,
              ),
              items: List.generate(12, (i) => DropdownMenuItem(
                value: i + 1,
                child: Text(_monthNames[i]),
              )),
              onChanged: (v) { if (v != null) onChanged(v, year); },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonFormField<int>(
              initialValue: year,
              decoration: const InputDecoration(
                labelText: 'Year',
                isDense:   true,
              ),
              items: List.generate(5, (i) {
                final y = DateTime.now().year - i;
                return DropdownMenuItem(value: y, child: Text('$y'));
              }),
              onChanged: (v) { if (v != null) onChanged(month, v); },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Detail screen ─────────────────────────────────────────────────────────────

class PayslipDetailScreen extends StatelessWidget {
  const PayslipDetailScreen({super.key, required this.payslip});

  final Payslip payslip;

  @override
  Widget build(BuildContext context) {
    final s          = payslip.salaryStructure;
    final fmt        = NumberFormat.currency(symbol: '${s.currency} ');
    final monthLabel = DateFormat.MMMM().format(DateTime(payslip.year, payslip.month));

    return Scaffold(
      appBar: AppBar(
        title: Text('$monthLabel ${payslip.year}'),
        actions: [
          IconButton(
            tooltip:   'Download PDF',
            icon:      const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => _downloadPdf(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ContentConstraint(
          maxWidth: 640,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionHeader('Employee'),
              _DetailRow('Name',      payslip.employeeName),
              _DetailRow('Period',    '$monthLabel ${payslip.year}'),
              _DetailRow('Generated', formatDate(payslip.generatedAt)),
              _DetailRow('Status',    payslip.status.toUpperCase()),
              const Divider(height: 24),
              _SectionHeader('Earnings'),
              _DetailRow('Base Salary',           fmt.format(s.baseSalary)),
              _DetailRow('Transport Allowance',   fmt.format(s.transportAllowance)),
              _DetailRow('Housing Allowance',     fmt.format(s.housingAllowance)),
              _DetailRow('Meal Allowance',        fmt.format(s.mealAllowance)),
              _DetailRow('Overtime Pay',          fmt.format(s.overtimePay)),
              _DetailRow('Bonus',                 fmt.format(s.bonus)),
              _TotalRow('Gross Salary',           fmt.format(s.grossSalary)),
              const Divider(height: 24),
              _SectionHeader('Deductions'),
              _DetailRow('Tax',          fmt.format(s.taxDeduction)),
              _DetailRow('NSSF',         fmt.format(s.nssf)),
              _DetailRow('Unpaid Leave', fmt.format(s.unpaidLeaveDeduction)),
              const Divider(height: 24),
              _TotalRow('Net Salary', fmt.format(s.netSalary), highlight: true),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _downloadPdf(BuildContext context) async {
    try {
      final bytes = await _buildPdf();
      final dir   = await getTemporaryDirectory();
      final file  = File(
        '${dir.path}/payslip_${payslip.employeeId}_${payslip.year}_${payslip.month}.pdf',
      );
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'Payslip '
            '${DateFormat.MMMM().format(DateTime(payslip.year, payslip.month))} '
            '${payslip.year}',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('PDF error: $e')));
      }
    }
  }

  Future<List<int>> _buildPdf() async {
    final doc        = pw.Document();
    final s          = payslip.salaryStructure;
    final fmt        = NumberFormat.currency(symbol: '${s.currency} ');
    final monthLabel = DateFormat.MMMM()
        .format(DateTime(payslip.year, payslip.month));

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin:     const pw.EdgeInsets.all(32),
      build:      (pw.Context ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text('PAYSLIP',
              style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Text('$monthLabel ${payslip.year}'),
          pw.Text('Employee: ${payslip.employeeName}'),
          pw.Text('Generated: ${formatDate(payslip.generatedAt)}'),
          pw.Divider(),
          pw.Text('Earnings',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          _pdfRow('Base Salary',         fmt.format(s.baseSalary)),
          _pdfRow('Transport Allowance', fmt.format(s.transportAllowance)),
          _pdfRow('Housing Allowance',   fmt.format(s.housingAllowance)),
          _pdfRow('Meal Allowance',      fmt.format(s.mealAllowance)),
          _pdfRow('Overtime Pay',        fmt.format(s.overtimePay)),
          _pdfRow('Bonus',               fmt.format(s.bonus)),
          _pdfRow('Gross Salary',        fmt.format(s.grossSalary), bold: true),
          pw.Divider(),
          pw.Text('Deductions',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          _pdfRow('Tax',          fmt.format(s.taxDeduction)),
          _pdfRow('NSSF',         fmt.format(s.nssf)),
          _pdfRow('Unpaid Leave', fmt.format(s.unpaidLeaveDeduction)),
          pw.Divider(),
          _pdfRow('Net Salary', fmt.format(s.netSalary), bold: true),
        ],
      ),
    ));

    return doc.save();
  }

  pw.Widget _pdfRow(String label, String value, {bool bold = false}) {
    final style = bold
        ? pw.TextStyle(fontWeight: pw.FontWeight.bold)
        : const pw.TextStyle();
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style),
          pw.Text(value, style: style),
        ],
      ),
    );
  }
}

// ── Small helpers ─────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow(this.label, this.value, {this.highlight = false});
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium?.copyWith(
          color: highlight ? Theme.of(context).colorScheme.primary : null,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}
