class AttendanceRecord {
  final String attendanceId;
  final String sessionId;
  final String studentId;
  final String studentName;
  final String status;
  final String scannedAt;

  const AttendanceRecord({
    required this.attendanceId,
    required this.sessionId,
    required this.studentId,
    required this.studentName,
    required this.status,
    required this.scannedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'sessionId': sessionId,
      'studentId': studentId,
      'studentName': studentName,
      'status': status,
      'scannedAt': scannedAt,
    };
  }

  factory AttendanceRecord.fromJson(String id, Map<dynamic, dynamic> json) {
    return AttendanceRecord(
      attendanceId: id,
      sessionId: json['sessionId'] ?? 'sess_csit284_g01',
      studentId: json['studentId'] ?? '',
      studentName: json['studentName'] ?? '',
      status: json['status'] ?? 'Present',
      scannedAt: json['scannedAt'] ?? '',
    );
  }
}
