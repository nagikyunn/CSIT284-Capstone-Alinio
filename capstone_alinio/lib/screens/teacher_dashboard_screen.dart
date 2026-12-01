import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:capstone_alinio/data/dummy_data.dart';
import 'package:capstone_alinio/models/attendance_model.dart';
import 'package:capstone_alinio/services/firebase_service.dart';
import 'package:capstone_alinio/widgets/attendance_tile.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final isActive = await FirebaseService.fetchSessionStatus();
      final records = await FirebaseService.fetchAttendanceRecords();
      if (!mounted) return;
      setState(() {
        AppStateData.isSessionActive = isActive;
        AppStateData.liveAttendanceList = records;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load from Firebase: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleSession() async {
    final nextActive = !AppStateData.isSessionActive;
    setState(() {
      AppStateData.isSessionActive = nextActive;
      if (!nextActive) {
        AppStateData.liveAttendanceList.clear();
      }
    });

    try {
      await FirebaseService.setSessionStatus(
        nextActive,
        AppStateData.activeQrToken,
      );
      if (nextActive) {
        final records = await FirebaseService.fetchAttendanceRecords();
        if (!mounted) return;
        setState(() => AppStateData.liveAttendanceList = records);
      } else {
        await FirebaseService.clearAllAttendance();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Firebase session error: $e')));
    }
  }

  String _nextStatus(String current) {
    if (current == 'Present') return 'Late';
    if (current == 'Late') return 'Absent';
    return 'Present';
  }

  Future<void> _cycleStatus(AttendanceRecord record, int index) async {
    final updatedStatus = _nextStatus(record.status);
    final updatedTime = TimeOfDay.now().format(context);

    setState(() {
      AppStateData.liveAttendanceList[index] = AttendanceRecord(
        attendanceId: record.attendanceId,
        sessionId: record.sessionId,
        studentId: record.studentId,
        studentName: record.studentName,
        status: updatedStatus,
        scannedAt: updatedTime,
      );
    });

    try {
      await FirebaseService.updateAttendanceStatus(
        record.attendanceId,
        updatedStatus,
        updatedTime,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to update status: $e')));
    }
  }

  Future<void> _deleteRecord(AttendanceRecord record, int index) async {
    setState(() {
      AppStateData.liveAttendanceList.removeAt(index);
    });

    try {
      await FirebaseService.deleteAttendanceRecord(record.attendanceId);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to delete record: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Teacher Dashboard - ${currentClassInfo['section']}'),
        actions: [
          IconButton(
            onPressed: _loadInitialData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.blue.shade50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStateData.isSessionActive
                          ? 'Status: Session Active'
                          : 'Status: No Active Session',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppStateData.isSessionActive
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${currentClassInfo['class_id']} - ${currentClassInfo['class_name']}',
                    ),
                  ],
                ),
                ElevatedButton(
                  onPressed: _toggleSession,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppStateData.isSessionActive
                        ? Colors.red
                        : Colors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    AppStateData.isSessionActive
                        ? 'End Session'
                        : 'Start Session',
                  ),
                ),
              ],
            ),
          ),
          if (AppStateData.isSessionActive)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      const Text(
                        'Scan QR Code to Check In',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      QrImageView(
                        data: AppStateData.activeQrToken,
                        version: QrVersions.auto,
                        size: 180.0,
                        backgroundColor: Colors.white,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Token: ${AppStateData.activeQrToken}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Live Attendance List',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : AppStateData.liveAttendanceList.isEmpty
                ? const Center(child: Text('No students checked in yet.'))
                : ListView.builder(
                    itemCount: AppStateData.liveAttendanceList.length,
                    itemBuilder: (context, index) {
                      final record = AppStateData.liveAttendanceList[index];
                      return Row(
                        children: [
                          Expanded(child: AttendanceTile(record: record)),
                          TextButton(
                            onPressed: () => _cycleStatus(record, index),
                            child: Text(record.status),
                          ),
                          IconButton(
                            onPressed: () => _deleteRecord(record, index),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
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
}
