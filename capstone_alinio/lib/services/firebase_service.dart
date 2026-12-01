import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:capstone_alinio/models/attendance_model.dart';

class FirebaseService {
  static const String baseUrl =
      'https://flutter-apps-429c1-default-rtdb.firebaseio.com/capstone_alinio';

  static Future<bool> fetchSessionStatus() async {
    final response = await http.get(Uri.parse('$baseUrl/session.json'));
    if (response.statusCode == 200 && response.body != 'null') {
      final data = json.decode(response.body) as Map<String, dynamic>;
      return data['isActive'] ?? false;
    }
    return false;
  }

  static Future<void> setSessionStatus(bool isActive, String qrToken) async {
    await http.put(
      Uri.parse('$baseUrl/session.json'),
      body: json.encode({
        'isActive': isActive,
        'qrToken': qrToken,
        'updatedAt': DateTime.now().toIso8601String(),
      }),
    );
  }

  static Future<List<AttendanceRecord>> fetchAttendanceRecords() async {
    final response = await http.get(Uri.parse('$baseUrl/attendance.json'));
    if (response.statusCode == 200 && response.body != 'null') {
      final Map<String, dynamic> data = json.decode(response.body);
      final List<AttendanceRecord> loaded = [];
      data.forEach((key, value) {
        loaded.add(AttendanceRecord.fromJson(key, value));
      });
      return loaded.reversed.toList();
    }
    return [];
  }

  static Future<AttendanceRecord> addAttendanceRecord(
    AttendanceRecord record,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/attendance.json'),
      body: json.encode(record.toJson()),
    );
    final responseData = json.decode(response.body);
    return AttendanceRecord(
      attendanceId: responseData['name'],
      sessionId: record.sessionId,
      studentId: record.studentId,
      studentName: record.studentName,
      status: record.status,
      scannedAt: record.scannedAt,
    );
  }

  static Future<void> updateAttendanceStatus(
    String attendanceId,
    String newStatus,
    String newTime,
  ) async {
    await http.patch(
      Uri.parse('$baseUrl/attendance/$attendanceId.json'),
      body: json.encode({'status': newStatus, 'scannedAt': newTime}),
    );
  }

  static Future<void> deleteAttendanceRecord(String attendanceId) async {
    await http.delete(Uri.parse('$baseUrl/attendance/$attendanceId.json'));
  }

  static Future<void> clearAllAttendance() async {
    await http.delete(Uri.parse('$baseUrl/attendance.json'));
  }
}
