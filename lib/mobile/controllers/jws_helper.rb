module Mobile::Controllers::JwsHelper
  include Mobile::Constants

  def verify_jwt_tokens(token, domain)
    attestation = Hash[fs_integrity: false]
    begin
      decoded_token = JWT.decode(token, nil, false)
      payload = decoded_token[0] if decoded_token && decoded_token[0].present?
      unless payload.nil?
        attestation[:ctsProfileMatch] = payload[CTS_PROFILE_MATCH] ? payload[CTS_PROFILE_MATCH] : false
        attestation[:basicIntegrity] = payload[BASIC_INTEGRITY] ? payload[BASIC_INTEGRITY] : false
        domain_check = (payload[NONCE] ? (Digest::SHA256.base64digest(domain) == payload[NONCE]) : false)
        return attestation unless domain_check
        apk_package_name_check = (payload[APK_PACKAGE_NAME] ? (DEFAULT_APK_PKG_NAME == payload[APK_PACKAGE_NAME]) : false)
        return attestation unless apk_package_name_check
        time_check = (payload[TIMESTAMP_MS] ? (((Time.now.to_f * TIME_CONSTANT).to_i - payload[TIMESTAMP_MS].to_i) < TIME_LIMIT) : false)
        return attestation unless time_check
        attestation[:fs_integrity] = true
      end
      return attestation
    rescue => e
      NewRelic::Agent.notice_error(e, { account_id: current_account.id, account_domain_name: current_account.full_domain, message: "Error while verifying mobile device attestation - #{e.message}" })
      return attestation
    end
  end

  def verify_jwt_tokens_with_play_integrity(token, received_domain)
    attestation = Hash[fs_integrity: false]
    begin
      decoded_token = get_decoded_token(token)
      if decoded_token.key?(:tokenPayloadExternal)
        payload = decoded_token[:tokenPayloadExternal]
        device_integrity_verdict = payload.dig(:deviceIntegrity, :deviceRecognitionVerdict)
        return attestation unless device_integrity_verdict
        attestation[:ctsProfileMatch] = device_integrity_verdict.include?('MEETS_DEVICE_INTEGRITY') || false
        attestation[:basicIntegrity] = device_integrity_verdict.include?('MEETS_BASIC_INTEGRITY') || false
        domain = received_domain.length < 16 ? received_domain + NONCE_DOMAIN_CONST : received_domain
        return attestation unless request_details_validation(payload[:requestDetails], domain)
        attestation[:fs_integrity] = true
      end
      return attestation
    rescue Exception => e
      if CIRCUIT_BOX_ERRORS.include?(e.class)
        NewRelic::Agent.notice_error(e, { account_id: current_account.id, account_domain_name: current_account.full_domain, message: "Circuit Break Error - #{e.message}" })
      else
        NewRelic::Agent.notice_error(e, { account_id: current_account.id, account_domain_name: current_account.full_domain, message: "Error while verifying mobile device attestation with play integrity - #{e.message}" })
      end
      return attestation
    end
  end

  private

  def get_decoded_token(integrity_token)
    cred_hash = Google::Auth::DefaultCredentials.make_creds(
            json_key_io: File.open(SECRETS_PATH),
            scope: PLAY_INTEGRITY_SCOPE
    ).fetch_access_token!
    response = {}
    url_params = {
      method: :post,
      url: DECODE_URL,
      headers: fetch_base_headers(cred_hash['access_token']),
      payload: {"integrity_token" => integrity_token},
      timeout: AppConfig[:google_play_integrity][:api_timeout],
      read_timeout: circuit_config[:read_timeout],
      open_timeout: circuit_config[:open_timeout]
    }
    circuit.run do
      response = RestClient::Request.execute(url_params)
    end
    JSON.parse(response).deep_symbolize_keys!
  end

  def circuit
    Circuitbox.circuit(:google_play_integrity, circuit_config)
  end

  def circuit_config
    @circuit_config ||= CircuitConstants.get_config[:google_play_integrity]
  end

  def fetch_base_headers(access_token)
    {
      'Authorization': "Bearer #{access_token}",
      'Accept': 'application/json',
      'Content-Type': 'application/json'
    }
  end

  def request_details_validation(request_details, domain)
    return false unless request_details
    url_safe_result = url_safe_encode_sha256(domain)
    valid_request_package?(request_details) && request_details[:nonce].eql?(url_safe_result) && timestamp_valid?(request_details)
  end

  def valid_request_package?(request_details)
    request_details[:requestPackageName].eql?(DEFAULT_APK_PKG_NAME)
  end

  def url_safe_encode_sha256(domain)
    Base64.strict_encode64(Digest::SHA256.digest(domain)).tr('+/', '-_')
  end

  def timestamp_valid?(request_details)
    return false unless request_details.key?(:timestampMillis)
    (Time.now.to_f * TIME_CONSTANT).to_i - request_details[:timestampMillis].to_i < TIME_LIMIT
  end
end
