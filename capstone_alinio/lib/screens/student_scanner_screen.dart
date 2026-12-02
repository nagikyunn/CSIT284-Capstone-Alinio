import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:capstone_alinio/data/dummy_data.dart';
import 'package:capstone_alinio/models/student_model.dart';
import 'package:capstone_alinio/models/attendance_model.dart';
import 'package:capstone_alinio/services/firebase_service.dart';

class StudentScannerScreen extends StatefulWidget {
  const StudentScannerScreen({super.key});

  @override
  State<StudentScannerScreen> createState() => _StudentScannerScreenState();
}

class _StudentScannerScreenState extends State<StudentScannerScreen> {
  Student? _selectedStudent;
  final MobileScannerController _controller = MobileScannerController();
  bool _isSaving = false;
  bool _isScanningLocked = false;

  @override
  void initState() {
    super.initState();
    _selectedStudent = dummyStudents.first;
    _syncFromFirebase();
  }

  Future<void> _syncFromFirebase() async {
    try {
      final isActive = await FirebaseService.fetchSessionStatus();
      final records = await FirebaseService.fetchAttendanceRecords();
      if (!mounted) return;
      setState(() {
        AppStateData.isSessionActive = isActive;
        AppStateData.liveAttendanceList = records;
      });
    } catch (_) {}
  }

  Future<void> _markAttendance(String status, {String? scannedToken}) async {
    if (_isSaving) return;

    final isActive = await FirebaseService.fetchSessionStatus();
    if (!mounted) return;
    setState(() => AppStateData.isSessionActive = isActive);

    if (!isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Error: No active session! Ask the teacher to start a session first.',
          ),
        ),
      );
      return;
    }

    if (scannedToken != null &&
        scannedToken.trim().isNotEmpty &&
        scannedToken.trim() != AppStateData.activeQrToken) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid or expired QR token.')),
      );
      return;
    }

    if (_selectedStudent == null) return;

    setState(() => _isSaving = true);

    try {
      final existingIndex = AppStateData.liveAttendanceList.indexWhere(
        (record) => record.studentId == _selectedStudent!.studentId,
      );
      final nowTime = TimeOfDay.now().format(context);

      if (existingIndex != -1) {
        final existingRecord = AppStateData.liveAttendanceList[existingIndex];
        await FirebaseService.updateAttendanceStatus(
          existingRecord.attendanceId,
          status,
          nowTime,
        );
      } else {
        final newRecord = AttendanceRecord(
          attendanceId: DateTime.now().millisecondsSinceEpoch.toString(),
          sessionId: "sess_csit284_g01",
          studentId: _selectedStudent!.studentId,
          studentName: _selectedStudent!.name,
          status: status,
          scannedAt: nowTime,
        );
        await FirebaseService.addAttendanceRecord(newRecord);
      }

      final updatedRecords = await FirebaseService.fetchAttendanceRecords();
      if (!mounted) return;
      setState(() {
        AppStateData.liveAttendanceList = updatedRecords;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_selectedStudent!.name} marked as $status!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to sync attendance: $e')));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _handleBarcodeDetect(BarcodeCapture capture) async {
    if (_isScanningLocked || _isSaving) return;
    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue;
      if (code != null && code.isNotEmpty) {
        _isScanningLocked = true;
        await _markAttendance("Present", scannedToken: code);
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) {
          _isScanningLocked = false;
        }
        break;
      }
    }
  }

  Color _statusColor(String status) {
    if (status == 'Present') return const Color(0xFF15803D);
    if (status == 'Late') return const Color(0xFFB45309);
    return const Color(0xFFB91C1C);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final presentCount = AppStateData.liveAttendanceList
        .where((r) => r.status == "Present")
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Scanner'),
        actions: [
          IconButton(
            onPressed: _syncFromFirebase,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Student Profile (Testing Mode)',
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<Student>(
                      initialValue: _selectedStudent,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(
                          Icons.person_outline_rounded,
                          color: Color(0xFF334155),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      items: dummyStudents.map((student) {
                        return DropdownMenuItem(
                          value: student,
                          child: Text('${student.name} (${student.studentId})'),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() {
                          _selectedStudent = val;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              height: 175,
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF334155),
                  width: 1.5,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  children: [
                    MobileScanner(
                      controller: _controller,
                      onDetect: _handleBarcodeDetect,
                    ),
                    Center(
                      child: Container(
                        width: 125,
                        height: 125,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.white70,
                            width: 2.5,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Align QR code inside frame',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                        _isSaving ? null : () => _markAttendance("Present"),
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Simulate Present'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                        _isSaving ? null : () => _markAttendance("Absent"),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: const Text('Mark Absent'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFB91C1C),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Real-Time Attendance Feed',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$presentCount / ${dummyStudents.length} Present',
                    style: textTheme.labelMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: AppStateData.liveAttendanceList.isEmpty
                  ? Center(
                      child: Text(
                        'No attendance logs yet. Use the buttons above to test.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF475569),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: AppStateData.liveAttendanceList.length,
                      itemBuilder: (context, index) {
                        final record = AppStateData.liveAttendanceList[index];
                        final badgeColor = _statusColor(record.status);
                        final isPresent = record.status == "Present";

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: badgeColor,
                              child: Icon(
                                isPresent
                                    ? Icons.check_rounded
                                    : record.status == "Late"
                                        ? Icons.schedule_rounded
                                        : Icons.close_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              record.studentName,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            subtitle: Text(
                              '${record.studentId} • ${record.scannedAt}',
                              style: textTheme.bodySmall?.copyWith(
                                color: const Color(0xFF475569),
                              ),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                record.status,
                                style: textTheme.labelMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}