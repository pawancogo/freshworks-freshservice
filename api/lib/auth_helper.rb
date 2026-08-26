class AuthHelper
  class << self
    include Itil::ServiceAuth

    SERVICE_CONFIGS = Psych.load_file(
      Rails.root.join('config', 'service_configs.yml')
    )[Rails.env]['service_configs'].deep_symbolize_keys!

    FRESH_ID_ENABLED_SOURCE = ['marketplace'].deep_freeze
    PRIVATE_API_EXCLUSION_LIST = ['support/guests/attachments', 'attachments', 'attachments/itil_attachments', 'field_finder/contacts', 'channel/channel_audit_logs', 'inline_images', 'expression_evaluation'].deep_freeze

    def get_email_user(username, pwd, ip)
      user = User.find_by_user_emails(username) # existing method used by authlogic to find user
      Rails.logger.info("Basic Auth Used - Account: #{Account.current.id} - User: #{user&.id}")
      if user && !user.deleted
        valid_pwd = Account.current.freshid_integration_enabled? ? user.valid_freshid_password?(pwd) : user.valid_password?(pwd)
        user.update_failed_login_count(valid_pwd, username, ip)
      end
    end

    # Authlogic does not change the column values if logged in by a session, cookie, or basic http auth
    def get_token_user(username)
      begin
        users = User.where(single_access_token: username)
        user = users.detect { |usr| usr.single_access_token == username }
        return user if user_active_and_valid?(user)
      rescue ActiveRecord::StatementInvalid => e
        Rails.logger.error("#{e.message}")
        return nil
      end
    end

    def user_active_and_valid?(user)
      user && !user.deleted && !user.blocked && user.active? && user.api_key_enabled?
    end

    def get_integration_auth_user(username, pwd, channel)
      app = Account.current.installed_app_data(channel)
      if app.service_authentication && check_auth_from_jwt(username)
        user = Account.current.users.find_by(id: pwd)
        return user if user && !user.deleted && !user.blocked && user.active?
      end
    end

    def decode_secret_elm(elm)
      decoded_elm = Base64.urlsafe_decode64(elm)
      return OpenSSL::BN.new(decoded_elm, 2)
    end

    def get_pub_key(secret)
      return nil if secret.blank?
      n = decode_secret_elm(secret['n'])
      e = decode_secret_elm(secret['e'])
      asn1 = OpenSSL::ASN1::Sequence([
        OpenSSL::ASN1::Integer.new(n),
        OpenSSL::ASN1::Integer.new(e)
      ])
      OpenSSL::PKey::RSA.new(asn1.to_der)
    end

    def get_decoded_jwt_token(token)
      JSON.parse(jwt_decode64(token.split('.')[0]))
    end

    def validate_mobile_access_token(access_token, freshid_uid)
      begin
        headers_hash = get_decoded_jwt_token(access_token)
        decoded_payload = validate_fid_oauth_token(access_token, headers_hash)
        return false if decoded_payload.nil?
        decoded_payload[0]['sub'].to_s.eql?(freshid_uid.to_s)
      rescue => e
        Rails.logger.info "An error occurred in validate mobile access token: #{e.message}"
        false
      end
    end

    def validate_fid_token(token)
      begin
        headers_hash = get_decoded_jwt_token(token)
        secret = retrieve_fid_secret_from_cache(headers_hash['kid'].to_s) if headers_hash['kid'].present?
        pub_key = get_pub_key(secret)
        JWT.decode token, pub_key
      rescue => e
        Rails.logger.error("Error while authenticating - #{e.message} for FrsshId token validation")
        return false
      end
    end

    def validate_fid_oauth_token(token, headers_hash)
      secret = retrieve_fid_oauth_secret_from_cache(headers_hash['kid'].to_s) if headers_hash['kid'].present?
      pub_key = get_pub_key(secret)
      JWT.decode token, pub_key
    end

    def validate_service_token(token)
      payload = JSON.parse(jwt_decode64(token.split('.')[1]))
      service_type = payload["iss"]
      service_secret = get_service_secret(service_type) if service_type.present? && payload["exp"].present?
      (service_secret.present? && JWT.decode(token, service_secret)) ? true : false
    rescue => e
      NewRelic::Agent.notice_error(e, { account_id: Account.current.id, message: "Error while authenticating - #{e.message}"})
      false
    end

    def validate_account_in_jwt_token(jwt_token)
      token = check_jwt_format(jwt_token)
      payload = JSON.parse(jwt_decode64(token.split('.')[1]))
      payload['account_id'].to_i == Account.current.id
    end

    def get_user_by_username(username, allow_inactive_user = false)
      user = username.try(:include?, '@') ? User.find_by_user_emails(username) : User.find_by(id: username)
      user if user && user.alive? && (allow_inactive_user || user.active?)
    end

    def get_user_by_fid_uid(uuid)
      authorization = Account.current.authorizations.select('user_id').find_by(uid: uuid)
      return if authorization.nil?
      user = Account.current.users.find_by(id: authorization.user_id)
      user if user&.alive? && user.active?
    end

    def check_jwt_format(token)
      return if token.blank?
      token = token.split(' ')
      token[1] if token.size == 2 && token[1].split('.').size == 3
    end

    def get_pvt_api_exclusion_list
      PRIVATE_API_EXCLUSION_LIST
    end

    def get_freshid_enabled_source?(headers)
      FRESH_ID_ENABLED_SOURCE.include?(headers["X-FW-SOURCE"]) && headers["Authorization"] =~ /^Bearer (.*)/
    end

    def freshid_oauth_token?(auth)
      auth&.starts_with?("Bearer #{FsApi::Auth::FidOauthAuthenticator::FID_OAUTH_TOKEN_FORMAT}")
    end

    def freshid_token(headers)
      headers['x-fid-authorization']
    end

    def freshid_token_present?(headers)
      headers.key?('x-fid-authorization')
    end

    def get_service_secret(service_type)
      config = SERVICE_CONFIGS[service_type.to_sym]
      config.is_a?(Hash) ? config[:client_secret] : config
    end

    def get_iam_service_secret(service_type)
      SERVICE_CONFIGS[:fs_iam_auth][service_type.to_sym]
    end

    def build_iam_jwt_with_bearer(client_id, user)
      "Bearer #{build_iam_jwt(client_id, user)}"
    end

    def token_expiry_time
      @token_expiry_time ||= 15.minutes.to_i
    end

    def issuer(auth)
      JSON.parse(Base64.decode64(auth.split('.')[1]))['iss']
    rescue StandardError => e
      Rails.logger.info("Rescue in Auth Issuer: #{e.to_s}")
      nil
    end

    def valid_organisation?(organisation_domain)
      Account.current.organisation_domain.eql?(organisation_domain)
    end

    def valid_organisation_by_id?(org_id)
      Account.current.organisation_from_cache.try(:org_uid).eql?(org_id)
    end

    def devops_secret
      SERVICE_CONFIGS[:devops_platform][:devops_client_secret]
    end
  end
end
