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

  @override
  Widget build(BuildContext context) {
    final presentCount = AppStateData.liveAttendanceList
        .where((r) => r.status == "Present")
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Scanner & Attendance Log'),
        actions: [
          IconButton(
            onPressed: _syncFromFirebase,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Select Student Profile (Testing Mode):',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<Student>(
              value: _selectedStudent,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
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
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  children: [
                    MobileScanner(
                      controller: _controller,
                      onDetect: _handleBarcodeDetect,
                    ),
                    Center(
                      child: Container(
                        width: 130,
                        height: 130,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.green, width: 3),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => _markAttendance("Present"),
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: const Text('Simulate Present'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => _markAttendance("Absent"),
                    icon: const Icon(Icons.cancel, size: 18),
                    label: const Text('Mark Absent'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Real-Time Attendance Feed',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Chip(
                  label: Text(
                    '$presentCount / ${dummyStudents.length} Present',
                  ),
                  backgroundColor: Colors.blue.shade50,
                  labelStyle: TextStyle(
                    color: Colors.blue.shade800,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: AppStateData.liveAttendanceList.isEmpty
                  ? const Center(
                      child: Text(
                        'No attendance logs yet. Use the buttons above to test!',
                      ),
                    )
                  : ListView.builder(
                      itemCount: AppStateData.liveAttendanceList.length,
                      itemBuilder: (context, index) {
                        final record = AppStateData.liveAttendanceList[index];
                        final isPresent = record.status == "Present";
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isPresent
                                  ? Colors.green.shade100
                                  : Colors.red.shade100,
                              child: Icon(
                                isPresent ? Icons.check : Icons.close,
                                color: isPresent ? Colors.green : Colors.red,
                                size: 18,
                              ),
                            ),
                            title: Text(
                              record.studentName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              'ID: ${record.studentId} • ${record.scannedAt}',
                            ),
                            trailing: Text(
                              record.status,
                              style: TextStyle(
                                color: isPresent ? Colors.green : Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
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
