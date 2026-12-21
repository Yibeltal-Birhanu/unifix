import '../api/api_exception.dart';
import 'app_language.dart';
import 'app_strings.dart';

/// Translate only known server labels. Names, descriptions and notes belong
/// to their authors and are displayed verbatim.
extension ServerStrings on AppStrings {
  String roleName(String role) => switch (role) {
    'Student' => roleStudent,
    'Teacher' => roleTeacher,
    'CommunityWorker' => roleCommunity,
    'Technician' => switch (language) {
      AppLanguage.wal => 'Giigisso oosanchaa',
      AppLanguage.am => 'የጥገና ባለሙያ',
      AppLanguage.en => role,
    },
    _ => role,
  };

  String locationType(String type) => switch (type) {
    'Room' => roomLabel,
    'Building' => buildingLabel,
    'Floor' when language == AppLanguage.wal => 'Pooqiya',
    'Facility' when language == AppLanguage.wal => locationLabel,
    _ => type,
  };

  String categoryNameFor(String name) {
    if (language != AppLanguage.wal) return name;
    return switch (name) {
      'Electrical' || 'Electricity' => 'Kareenttiyaa',
      'Plumbing' || 'Plumbing / Water' => 'Haattaa tuubuwa',
      'IT and Equipment' => 'IT-nne miishshata',
      'Furniture and Doors' => 'Keettaa miishshatanne penggeta',
      'Safety Hazard' => 'Metuwaa kaalettiyaabaa',
      'Furniture' => 'Keettaa miishshata',
      'Internet' || 'Network' => 'Intterneetiyaa',
      'Cleaning' || 'Cleaning and Hygiene' => 'Geessuwa',
      'General' => 'Ubbaa',
      'Other' => 'Haraa',
      _ => name,
    };
  }

  String timelineNote(String status, String note) {
    if (language != AppLanguage.wal) return note;
    if (status == 'Submitted') {
      if (note == 'Reported manually') return 'Kushiyan xaafettidi shiiqiis';
      const prefix = 'Reported via QR at ';
      if (note.startsWith(prefix)) {
        return '${note.substring(prefix.length)} QR koodiyan shiiqiis';
      }
    }
    if (status == 'Rejected' && note.startsWith('Duplicate of ')) {
      return 'Kasetida erissuwa ${note.substring('Duplicate of '.length)}';
    }
    // Translate the system prefix only. The reason after the colon is free text.
    final priority = RegExp(
      r'^Priority (Low|Normal|High|Urgent) → (Low|Normal|High|Urgent): ',
    );
    String change(String value) => value.replaceFirstMapped(
      priority,
      (match) =>
          '$priorityTitle ${priorityLabel(match[1]!)} → ${priorityLabel(match[2]!)}: ',
    );
    const assigned = 'Assigned to ';
    if (status == 'Assigned' && note.startsWith(assigned)) {
      final parts = note.substring(assigned.length).split('; priority ');
      final text = 'Oosoy ${parts.first}-w imettiis';
      if (parts.length == 1) return text;
      return '$text. ${change("Priority ${parts.skip(1).join('; priority ')}")}';
    }
    return change(note);
  }

  String sessionNotice(String message) {
    if (message == ApiException.timeoutMessage) return requestTimedOut;
    if (language != AppLanguage.wal) return message;
    return switch (message) {
      'Your session expired. Please sign in again.' => sessionExpired,
      'No connection. Check your internet and sign in again.' =>
        "Intterneetey baawa. Ne gakkettaa xeellada zaarettada gela.",
      _ => message,
    };
  }

  String get sessionExpired => 'Ne gelido wodey wuriis. Zaarettada gela.';

  String apiMessage(ApiException error, {String? fallback}) {
    if (error.isTimeout) return requestTimedOut;
    if (language != AppLanguage.wal) return error.message;
    if (error.isNetwork) return noConnectionTryAgain;
    if (error.message == AppStrings.en.requestCancelled) {
      return requestCancelled;
    }
    switch (error.code) {
      case 'registration_disabled':
        return 'Ha\'i ooratta akkawunttiya medhdhana danddayettenna. Giigisso biiruwa oycha.';
      case 'invalid_reset_token':
        return 'Oorattisso gathey bala woy wodey wuriis. Oorattaa oycha.';
      case 'invalid_password':
        return "Ne ha'i xuura qaalay bala.";
      case 'stale_row':
        return 'Naqaashay laamettiis. Oorattissada zaarettada mala.';
    }
    for (final field in error.fieldErrors.keys) {
      switch (field.toLowerCase()) {
        case 'universitycode':
          return 'Ha yuuniversitiyaa koodey erettibeenna. Koodiya xeella.';
        case 'universityidnumber':
          return 'Ne ID-yan yuuniversitiyaa koodeynne payduway de\'iyoogaa xeella. Leemisuwawu UGR-WSU-0001 woy TEA-WSU-0007.';
        case 'fullname':
          return enterFullName;
        case 'email':
          return enterValidEmail;
        case 'role':
          return chooseMemberRole;
        case 'joincode':
          return invalidJoinCode;
        case 'password':
        case 'newpassword':
          return passwordRequirementsHelp;
      }
    }
    return switch (error.statusCode) {
      400 || 422 => 'Ne xaafido naqaashaa xeellada zaarettada mala.',
      401 => sessionExpired,
      403 => 'Ha oosuwa oottanaawu neeyyo eeshshay baawa.',
      404 => fallback ?? 'Ne koyidoobay beettibeenna.',
      409 => 'Naqaashaa oorattissada zaarettada mala.',
      413 => photoTooLargeChooseUnder10,
      415 => "JPEG, PNG woy WebP misiliyaa go'etta.",
      429 => tooManyAttemptsWait,
      _ => fallback ?? somethingWrongTryAgain,
    };
  }

  // StatusChanged covers several transitions, so match the titles emitted by
  // NotificationRules. The body normally contains the original report title.
  String alertTitle(String title) {
    if (language != AppLanguage.wal) return title;
    final rating = RegExp(
      r'^Student verified fix \(([1-5])/5\)$',
    ).firstMatch(title);
    if (rating != null) return studentVerifiedBadge(int.parse(rating[1]!));
    return switch (title) {
      'New assigned task' => 'Ooratta oosoy neeyyo imettiis',
      'Your report is under review' ||
      'Report moved to review' => statusLabel('UnderReview'),
      'A technician was assigned to your report' => statusLabel('Assigned'),
      'Report assignment was updated' => 'Ooso imettay laamettiis',
      'Work was returned for rework' => 'Oosoy zaarettidi giigana mala simmiis',
      'Work is in progress on your report' ||
      'Report is in progress' => statusLabel('InProgress'),
      'Your report is on hold' ||
      'Report was put on hold' => statusLabel('OnHold'),
      'Your report is awaiting verification' ||
      'Report is awaiting verification' => statusLabel('PendingVerification'),
      'Your report was resolved' ||
      'Report was approved and resolved' => statusLabel('Resolved'),
      'Your report was rejected' ||
      'Report was rejected' => statusLabel('Rejected'),
      'Your report was reopened' ||
      'Report was reopened' => statusLabel('Reopened'),
      'Your report was withdrawn' ||
      'Report was withdrawn' => statusLabel('Withdrawn'),
      'A duplicate report was linked' ||
      'Your report was linked to an existing report' =>
        'Erissoy kasetida erissuwaara gattettiis',
      'Update' => statusLabel('Updated'),
      _ => title,
    };
  }

  String alertBody(String title, String body) {
    if (language != AppLanguage.wal) return body;
    if (title == 'Your report was linked to an existing report') {
      final match = RegExp(
        r"^(\S+): tracked under (\S+)\. You'll receive updates on the primary report\.$",
      ).firstMatch(body);
      if (match != null) {
        return '${match[1]} erissuwa ${match[2]} garssan kaalla.';
      }
    }
    if (title == 'A duplicate report was linked') {
      final match = RegExp(
        r'^(\S+): duplicate (\S+) linked by admin$',
      ).firstMatch(body);
      if (match != null) {
        return 'Haariyaagee ${match[2]} erissuwa ${match[1]}-ra gattiis.';
      }
    }
    return body;
  }
}
