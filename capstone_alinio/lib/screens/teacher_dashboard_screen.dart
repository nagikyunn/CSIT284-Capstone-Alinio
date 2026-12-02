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
  bool _isTogglingSession = false;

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
    if (_isTogglingSession) return;
    final nextActive = !AppStateData.isSessionActive;
    setState(() {
      _isTogglingSession = true;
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
    } finally {
      if (mounted) setState(() => _isTogglingSession = false);
    }
  }

  String _nextStatus(String current) {
    if (current == 'Present') return 'Late';
    if (current == 'Late') return 'Absent';
    return 'Present';
  }

  Color _statusColor(String status) {
    if (status == 'Present') return const Color(0xFF15803D);
    if (status == 'Late') return const Color(0xFFB45309);
    return const Color(0xFFB91C1C);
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
    final textTheme = Theme.of(context).textTheme;
    final isActive = AppStateData.isSessionActive;
    final records = AppStateData.liveAttendanceList;
    final presentCount = records.where((r) => r.status == 'Present').length;
    final lateCount = records.where((r) => r.status == 'Late').length;
    final absentCount = records.where((r) => r.status == 'Absent').length;

    return Scaffold(
      appBar: AppBar(
        title: Text('Teacher Dashboard • ${currentClassInfo['section']}'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadInitialData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
            decoration: const BoxDecoration(
              color: Color(0xFF1E293B),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.18),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isActive
                                ? const Color(0xFF15803D)
                                : const Color(0xFFB91C1C),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.circle,
                                size: 8,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isActive
                                    ? 'SESSION ACTIVE'
                                    : 'NO ACTIVE SESSION',
                                style: textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${currentClassInfo['class_id']} - ${currentClassInfo['class_name']}',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _isTogglingSession ? null : _toggleSession,
                    icon: Icon(
                      isActive
                          ? Icons.stop_circle_outlined
                          : Icons.play_circle_outline,
                      size: 18,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          isActive ? const Color(0xFFB91C1C) : Colors.white,
                      foregroundColor:
                          isActive ? Colors.white : const Color(0xFF1E293B),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    label: Text(isActive ? 'End Session' : 'Start Session'),
                  ),
                ],
              ),
            ),
          ),
          if (isActive)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        'Scan QR Code to Check In',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFF334155),
                            width: 1.5,
                          ),
                        ),
                        child: QrImageView(
                          data: AppStateData.activeQrToken,
                          version: QrVersions.auto,
                          size: 160.0,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          AppStateData.activeQrToken,
                          style: textTheme.labelMedium?.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                Text(
                  'Live Attendance',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const Spacer(),
                _StatBadge(
                  label: 'Present: $presentCount',
                  color: const Color(0xFF15803D),
                ),
                const SizedBox(width: 6),
                _StatBadge(
                  label: 'Late: $lateCount',
                  color: const Color(0xFFB45309),
                ),
                const SizedBox(width: 6),
                _StatBadge(
                  label: 'Absent: $absentCount',
                  color: const Color(0xFFB91C1C),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : records.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: const Icon(
                                Icons.people_outline_rounded,
                                size: 36,
                                color: Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No students checked in yet.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: const Color(0xFF475569),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: records.length,
                        itemBuilder: (context, index) {
                          final record = records[index];
                          final badgeColor = _statusColor(record.status);
                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 5),
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: AttendanceTile(record: record),
                                  ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () => _cycleStatus(record, index),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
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
                                  IconButton(
                                    onPressed: () =>
                                        _deleteRecord(record, index),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: Color(0xFFB91C1C),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}