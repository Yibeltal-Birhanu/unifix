/// Role helpers shared by routing and the reporting UI.
///
/// The phone reporting app is for anyone with a university ID: students,
/// teachers and community workers all report the same way. Technicians use the
/// task app; admins use the web dashboard.
const Set<String> reportingMemberRoles = <String>{
  'Student',
  'Teacher',
  'CommunityWorker',
};

/// True when the account can use the phone reporting app.
bool isReportingMember(Iterable<String>? roles) =>
    roles?.any(reportingMemberRoles.contains) ?? false;

/// True when the account uses the technician task app.
bool isTechnicianRole(Iterable<String>? roles) =>
    roles?.contains('Technician') ?? false;
