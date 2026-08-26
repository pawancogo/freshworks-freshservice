module MobileHelper
    def json_response
     @json ||= JSON.parse(response.body)
    end

    def api_login(user = nil)
     login_user = user || @agent
     @request.host = @account.full_domain
     @request.user_agent = "#{AppConfig[:app_name]}_Native_Android"
     @request.accept = "application/json"
     @request.env['HTTP_AUTHORIZATION'] = ActionController::HttpAuthentication::Basic.encode_credentials(login_user.mobile_auth_token, "X")
     @request.env["HTTP_ACCEPT"] = "application/json"
    end

    def token_generator domain
     nonce = Digest::SHA256.base64digest(domain)
     payload = {
      "nonce": nonce,
      "timestampMs": (Time.now.to_f * 1000).to_i,
      "apkPackageName": "com.freshservice.helpdesk",
      "apkDigestSha256": "62zaIjULZu5bCIDjFo/oZFGPQ8+BLMkLuCyllrhTeaY=",
      "ctsProfileMatch": true,
      "apkCertificateDigestSha256": [
        "OOE0VAO18a7wV/GYwdSFyiEIRCG+WbVBjYI4dMD+lZ8="
      ],
      "basicIntegrity": true,
      "advice": "RESTORE_TO_FACTORY_ROM,LOCK_BOOTLOADER"
     }
     token = JWT.encode(payload, '', 'HS256')
    end

    def play_integrity_token_generator domain
      nonce = Digest::SHA256.base64digest(domain)
      payload = {
        "nonce": nonce,
        "timestampMs": (Time.now.to_f * 1000).to_i,
        "apkPackageName": "com.freshservice.helpdesk",
        "apkDigestSha256": "62zaIjULZu5bCIDjFo/oZFGPQ8+BLMkLuCyllrhTeaY=",
        "ctsProfileMatch": true,
        "apkCertificateDigestSha256": [
          "OOE0VAO18a7wV/GYwdSFyiEIRCG+WbVBjYI4dMD+lZ8="
        ],
        "basicIntegrity": true,
        "advice": "RESTORE_TO_FACTORY_ROM,LOCK_BOOTLOADER"
      }
      token = JWT.encode(payload, '', 'HS256')
    end

    def get_stub_invalid_sha
      "{\n  \"tokenPayloadExternal\": {\n    \"requestDetails\": {\n      \"requestPackageName\": \"com.freshservice.helpdesk\",\n      \"timestampMillis\": \"1702461414503\",\n      \"nonce\": \"jBtSwNow-tDJ1LDVhsNAJLurf84cELHu2PgDTnM_ekw=\"\n    },\n    \"appIntegrity\": {\n      \"appRecognitionVerdict\": \"UNRECOGNIZED_VERSION\",\n      \"packageName\": \"com.freshservice.helpdesk\",\n      \"certificateSha256Digest\": [\n        \"_qwJTsODYtKlczpaZ7My_ZxQytlhsnMQW6h0FYqYtBg\"\n      ],\n      \"versionCode\": \"133\"\n    },\n    \"deviceIntegrity\": {\n      \"deviceRecognitionVerdict\": [\n        \"MEETS_DEVICE_INTEGRITY\"\n      ]\n    },\n    \"accountDetails\": {\n      \"appLicensingVerdict\": \"LICENSED\"\n    }\n  }\n}\n"
    end

    def get_stub_invalid_timestamp_resp
      "{\n  \"tokenPayloadExternal\": {\n    \"requestDetails\": {\n      \"requestPackageName\": \"com.freshservice.helpdesk\",\n      \"timestampMillis\": \"1702461414503\",\n      \"nonce\": \"k2-u5Ukk6jKzUUko0jvdlig5cdXD-swXaJE5BgeVK8Q=\"\n    },\n    \"appIntegrity\": {\n      \"appRecognitionVerdict\": \"UNRECOGNIZED_VERSION\",\n      \"packageName\": \"com.freshservice.helpdesk\",\n      \"certificateSha256Digest\": [\n        \"_qwJTsODYtKlczpaZ7My_ZxQytlhsnMQW6h0FYqYtBg\"\n      ],\n      \"versionCode\": \"133\"\n    },\n    \"deviceIntegrity\": {\n      \"deviceRecognitionVerdict\": [\n        \"MEETS_BASIC_INTEGRITY\"\n      ]\n    },\n    \"accountDetails\": {\n      \"appLicensingVerdict\": \"LICENSED\"\n    }\n  }\n}\n"
    end

    def get_stub_invalid_pkg
      "{\n  \"tokenPayloadExternal\": {\n    \"requestDetails\": {\n      \"requestPackageName\": \"com.freshservice.helpdummy\",\n      \"timestampMillis\": \"1702461414503\",\n      \"nonce\": \"k2-u5Ukk6jKzUUko0jvdlig5cdXD-swXaJE5BgeVK8Q=\"\n    },\n    \"appIntegrity\": {\n      \"appRecognitionVerdict\": \"UNRECOGNIZED_VERSION\",\n      \"packageName\": \"com.freshservice.helpdesk\",\n      \"certificateSha256Digest\": [\n        \"_qwJTsODYtKlczpaZ7My_ZxQytlhsnMQW6h0FYqYtBg\"\n      ],\n      \"versionCode\": \"133\"\n    },\n    \"deviceIntegrity\": {\n      \"deviceRecognitionVerdict\": [\n        \"MEETS_DEVICE_INTEGRITY\"\n      ]\n    },\n    \"accountDetails\": {\n      \"appLicensingVerdict\": \"LICENSED\"\n    }\n  }\n}\n"
    end

    def get_stub_no_time_stamp
      "{\n  \"tokenPayloadExternal\": {\n    \"requestDetails\": {\n      \"requestPackageName\": \"com.freshservice.helpdesk\",\n      \"timeMillis\": \"1702461414503\",\n      \"nonce\": \"k2-u5Ukk6jKzUUko0jvdlig5cdXD-swXaJE5BgeVK8Q=\"\n    },\n    \"appIntegrity\": {\n      \"appRecognitionVerdict\": \"UNRECOGNIZED_VERSION\",\n      \"packageName\": \"com.freshservice.helpdesk\",\n      \"certificateSha256Digest\": [\n        \"_qwJTsODYtKlczpaZ7My_ZxQytlhsnMQW6h0FYqYtBg\"\n      ],\n      \"versionCode\": \"133\"\n    },\n    \"deviceIntegrity\": {\n      \"deviceRecognitionVerdict\": [\n        \"MEETS_DEVICE_INTEGRITY\", \"MEETS_BASIC_INTEGRITY\"\n      ]\n    },\n    \"accountDetails\": {\n      \"appLicensingVerdict\": \"LICENSED\"\n    }\n  }\n}\n"
    end

    def get_stub_without_request_details
      "{\n  \"tokenPayloadExternal\": {\n    \"dumy\": {\n      \"requestPackageName\": \"com.freshservice.helpdummy\",\n      \"timestampMillis\": \"1702461414503\",\n      \"nonce\": \"k2-u5Ukk6jKzUUko0jvdlig5cdXD-swXaJE5BgeVK8Q=\"\n    },\n    \"appIntegrity\": {\n      \"appRecognitionVerdict\": \"UNRECOGNIZED_VERSION\",\n      \"packageName\": \"com.freshservice.helpdesk\",\n      \"certificateSha256Digest\": [\n        \"_qwJTsODYtKlczpaZ7My_ZxQytlhsnMQW6h0FYqYtBg\"\n      ],\n      \"versionCode\": \"133\"\n    },\n    \"deviceIntegrity\": {\n      \"deviceRecognitionVerdict\": [\n        \"MEETS_DEVICE_INTEGRITY\"\n      ]\n    },\n    \"accountDetails\": {\n      \"appLicensingVerdict\": \"LICENSED\"\n    }\n  }\n}\n"
    end

    def get_stub_success_resp
      time_stamp = (Time.now.to_f * 1000).to_i
      "{\n  \"tokenPayloadExternal\": {\n    \"requestDetails\": {\n      \"requestPackageName\": \"com.freshservice.helpdesk\",\n      \"timestampMillis\": \"#{time_stamp}\",\n      \"nonce\": \"k2-u5Ukk6jKzUUko0jvdlig5cdXD-swXaJE5BgeVK8Q=\"\n    },\n    \"appIntegrity\": {\n      \"appRecognitionVerdict\": \"UNRECOGNIZED_VERSION\",\n      \"packageName\": \"com.freshservice.helpdesk\",\n      \"certificateSha256Digest\": [\n        \"_qwJTsODYtKlczpaZ7My_ZxQytlhsnMQW6h0FYqYtBg\"\n      ],\n      \"versionCode\": \"133\"\n    },\n    \"deviceIntegrity\": {\n      \"deviceRecognitionVerdict\": [\n        \"MEETS_DEVICE_INTEGRITY\", \"MEETS_BASIC_INTEGRITY\"\n      ]\n    },\n    \"accountDetails\": {\n      \"appLicensingVerdict\": \"LICENSED\"\n    }\n  }\n}\n"
    end
end
