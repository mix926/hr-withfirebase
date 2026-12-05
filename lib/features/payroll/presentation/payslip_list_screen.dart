import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/payslip.dart';
import 'payroll_providers.dart';

/// Month names for the month picker.
final _monthNames = DateFormat.MMMM().dateSymbols.MONTHS;

/// Payslip list: employees see their own history; HR admins see a
/// per-month view across all employees.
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
  int _selectedYear = DateTime.now().year;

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
    final user = ref.watch(currentUserProvider);
    final isAdmin = user?.canViewCompensation ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payslips'),
        bottom: isAdmin
            ? TabBar(
                controller: _tabs,
                tabs: const [
                  Tab(text: 'My Payslips'),
                  Tab(text: 'All Employees'),
                ],
              )
            : null,
      ),
      body: isAdmin
          ? TabBarView(
              controller: _tabs,
              children: [
                _MyPayslipsTab(),
                _AdminPayslipsTab(
                  month: _selectedMonth,
                  year: _selectedYear,
                  onMonthYearChanged: (m, y) =>
                      setState(() {
                        _selectedMonth = m;
                        _selectedYear = y;
                      }),
                ),
              ],
            )
          : _MyPayslipsTab(),
    );
  }
}

// ── My Payslips tab ───────────────────────────────────────────────────────────

class _MyPayslipsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payslips = ref.watch(myPayslipsProvider);
    return payslips.when(
      loading: () => const LoadingShimmer(),
      error: (error, _) => ErrorView(
        message: error is Failure ? error.message : 'Failed to load payslips.',
        onRetry: () => ref.invalidate(myPayslipsProvider),
      ),
      data: (list) => list.isEmpty
          ? const EmptyStateView(message: 'No payslips generated yet.')
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (context, i) => _PayslipTile(payslip: list[i]),
            ),
    );
  }
}

// ── Admin "all employees" tab ─────────────────────────────────────────────────

class _AdminPayslipsTab extends ConsumerWidget {
  const _AdminPayslipsTab({
    required this.month,
    required this.year,
    required this.onMonthYearChanged,
  });

  final int month;
  final int year;
  final void Function(int month, int year) onMonthYearChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ym = (year: year, month: month);
    final payslips = ref.watch(allPayslipsProvider(ym));

    return Column(
      children: [
        _MonthYearPicker(
          month: month,
          year: year,
          onChanged: onMonthYearChanged,
        ),
        Expanded(
          child: payslips.when(
            loading: () => const LoadingShimmer(),
            error: (error, _) => ErrorView(
              message: error is Failure
                  ? error.message
                  : 'Failed to load payslips.',
              onRetry: () => ref.invalidate(allPayslipsProvider(ym)),
            ),
            data: (list) => list.isEmpty
                ? const EmptyStateView(
                    message: 'No payslips for this period.')
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    itemBuilder: (context, i) =>
                        _PayslipTile(payslip: list[i]),
                  ),
          ),
        ),
      ],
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
  final void Function(int month, int year) onChanged;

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
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: List.generate(
                12,
                (i) => DropdownMenuItem(
                  value: i + 1,
                  child: Text(_monthNames[i]),
                ),
              ),
              onChanged: (v) {
                if (v != null) onChanged(v, year);
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonFormField<int>(
              initialValue: year,
              decoration: const InputDecoration(
                labelText: 'Year',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: List.generate(
                5,
                (i) {
                  final y = DateTime.now().year - i;
                  return DropdownMenuItem(value: y, child: Text('$y'));
                },
              ),
              onChanged: (v) {
                if (v != null) onChanged(month, v);
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Payslip tile ──────────────────────────────────────────────────────────────

class _PayslipTile extends StatelessWidget {
  const _PayslipTile({required this.payslip});

  final Payslip payslip;

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat.currency(symbol: '${payslip.salaryStructure.currency} ');
    final monthLabel =
        DateFormat.MMMM().format(DateTime(payslip.year, payslip.month));
    final statusColor =
        payslip.isFinalized ? Colors.green : Colors.orange;

    return Card(
      child: ListTile(
        leading: const Icon(Icons.receipt_long_outlined),
        title: Text('$monthLabel ${payslip.year}'),
        subtitle: Text(
          'Net: ${fmt.format(payslip.salaryStructure.netSalary)}',
        ),
        trailing: Chip(
          label: Text(payslip.status),
          visualDensity: VisualDensity.compact,
          backgroundColor: statusColor.withValues(alpha: 0.15),
          side: BorderSide.none,
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PayslipDetailScreen(payslip: payslip),
          ),
        ),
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
    final s = payslip.salaryStructure;
    final fmt = NumberFormat.currency(symbol: '${s.currency} ');
    final monthLabel =
        DateFormat.MMMM().format(DateTime(payslip.year, payslip.month));

    return Scaffold(
      appBar: AppBar(
        title: Text('$monthLabel ${payslip.year}'),
        actions: [
          IconButton(
            tooltip: 'Download PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => _downloadPdf(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionHeader('Employee'),
          _DetailRow('Name', payslip.employeeName),
          _DetailRow('Period', '$monthLabel ${payslip.year}'),
          _DetailRow('Generated', formatDate(payslip.generatedAt)),
          _DetailRow('Status', payslip.status.toUpperCase()),
          const Divider(height: 24),
          _SectionHeader('Earnings'),
          _DetailRow('Base Salary', fmt.format(s.baseSalary)),
          _DetailRow('Transport Allowance', fmt.format(s.transportAllowance)),
          _DetailRow('Housing Allowance', fmt.format(s.housingAllowance)),
          _DetailRow('Meal Allowance', fmt.format(s.mealAllowance)),
          _DetailRow('Overtime Pay', fmt.format(s.overtimePay)),
          _DetailRow('Bonus', fmt.format(s.bonus)),
          _TotalRow('Gross Salary', fmt.format(s.grossSalary)),
          const Divider(height: 24),
          _SectionHeader('Deductions'),
          _DetailRow('Tax', fmt.format(s.taxDeduction)),
          _DetailRow('NSSF', fmt.format(s.nssf)),
          _DetailRow(
              'Unpaid Leave', fmt.format(s.unpaidLeaveDeduction)),
          const Divider(height: 24),
          _TotalRow('Net Salary', fmt.format(s.netSalary),
              highlight: true),
        ],
      ),
    );
  }

  Future<void> _downloadPdf(BuildContext context) async {
    try {
      final bytes = await _buildPdf();
      final dir = await getApplicationDocumentsDirectory();
      final monthLabel =
          DateFormat.MMMM().format(DateTime(payslip.year, payslip.month));
      final file = File(
        '${dir.path}/payslip_${payslip.employeeId}_${payslip.year}_${payslip.month}.pdf',
      );
      await file.writeAsBytes(bytes);
      if (context.mounted) {
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('PDF saved'),
            content: Text(
              'Payslip for $monthLabel ${payslip.year} saved to:\n${file.path}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF error: $e')),
        );
      }
    }
  }

  Future<List<int>> _buildPdf() async {
    final doc = pw.Document();
    final s = payslip.salaryStructure;
    final fmt = NumberFormat.currency(symbol: '${s.currency} ');
    final monthLabel =
        DateFormat.MMMM().format(DateTime(payslip.year, payslip.month));

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'PAYSLIP',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Text('$monthLabel ${payslip.year}'),
              pw.Text('Employee: ${payslip.employeeName}'),
              pw.Text('Generated: ${formatDate(payslip.generatedAt)}'),
              pw.Divider(),
              pw.Text('Earnings',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              _pdfRow('Base Salary', fmt.format(s.baseSalary)),
              _pdfRow('Transport Allowance',
                  fmt.format(s.transportAllowance)),
              _pdfRow('Housing Allowance', fmt.format(s.housingAllowance)),
              _pdfRow('Meal Allowance', fmt.format(s.mealAllowance)),
              _pdfRow('Overtime Pay', fmt.format(s.overtimePay)),
              _pdfRow('Bonus', fmt.format(s.bonus)),
              _pdfRow('Gross Salary', fmt.format(s.grossSalary),
                  bold: true),
              pw.Divider(),
              pw.Text('Deductions',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              _pdfRow('Tax', fmt.format(s.taxDeduction)),
              _pdfRow('NSSF', fmt.format(s.nssf)),
              _pdfRow(
                  'Unpaid Leave', fmt.format(s.unpaidLeaveDeduction)),
              pw.Divider(),
              _pdfRow('Net Salary', fmt.format(s.netSalary), bold: true),
            ],
          );
        },
      ),
    );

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
          Text(label,
              style: Theme.of(context).textTheme.bodyMedium),
          Text(value,
              style: Theme.of(context).textTheme.bodyMedium),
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
