/// Shapes of `/api/telephony/*`.
library;

class TwilioSetup {
  const TwilioSetup({
    required this.configured,
    required this.accountSid,
    required this.apiKeySid,
    required this.twimlAppSid,
    required this.phoneNumber,
    required this.defaultUserId,
    required this.ringMobileDefault,
  });

  factory TwilioSetup.fromJson(Map<String, dynamic> json) => TwilioSetup(
    configured: json['configured'] as bool,
    accountSid: json['account_sid'] as String?,
    apiKeySid: json['api_key_sid'] as String?,
    twimlAppSid: json['twiml_app_sid'] as String?,
    phoneNumber: json['phone_number'] as String?,
    defaultUserId: json['default_user_id'] as int?,
    ringMobileDefault: json['ring_mobile_default'] as bool,
  );

  final bool configured;
  final String? accountSid;
  final String? apiKeySid;
  final String? twimlAppSid;
  final String? phoneNumber;
  final int? defaultUserId;
  final bool ringMobileDefault;
}

class TelephonyConnection {
  const TelephonyConnection({
    required this.exotelConfigured,
    required this.callerId,
    required this.sid,
    required this.subdomain,
    required this.twilio,
  });

  factory TelephonyConnection.fromJson(Map<String, dynamic> json) =>
      TelephonyConnection(
        exotelConfigured: json['configured'] as bool,
        callerId: json['caller_id'] as String?,
        sid: json['sid'] as String?,
        subdomain: json['subdomain'] as String,
        twilio: TwilioSetup.fromJson(json['twilio'] as Map<String, dynamic>),
      );

  final bool exotelConfigured;
  final String? callerId;
  final String? sid;
  final String subdomain;
  final TwilioSetup twilio;
}

class MyTelephony {
  const MyTelephony({
    required this.phone,
    required this.twilioPhoneNumber,
    required this.ringMobile,
    required this.companyConfigured,
  });

  factory MyTelephony.fromJson(Map<String, dynamic> json) => MyTelephony(
    phone: json['phone'] as String?,
    twilioPhoneNumber: json['twilio_phone_number'] as String?,
    ringMobile: json['twilio_ring_mobile'] as bool,
    companyConfigured: json['twilio_configured'] as bool,
  );

  final String? phone;
  final String? twilioPhoneNumber;
  final bool ringMobile;
  final bool companyConfigured;
}

/// The call log row made before dialling; [dialTo] is what Twilio is given.
typedef StartedCall = ({int id, String dialTo});
