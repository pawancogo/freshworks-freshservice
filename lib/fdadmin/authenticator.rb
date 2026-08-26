# frozen_string_literal: true
class Fdadmin::Authenticator
  class << self
    def valid_fdadmin_digest?(options = {})
      valid_digest?(options.merge({ type: :fdadmin, current_secret: AdminApiConfig['secret_key'], old_secret: AdminApiConfig['old_secret_key'] }))
    end

    def valid_mkp_digest?(options = {})
      valid_digest?(options.merge({ type: :mkp, current_secret: AdminApiConfig['mkp_secret_key'], old_secret: AdminApiConfig['old_mkp_secret_key'] }))
    end

    def valid_kairos_digest?(options = {})
      valid_digest?(options.merge({ type: :kairos, current_secret: AdminApiConfig['kairos_secret_key'], old_secret: AdminApiConfig['old_kairos_secret_key'] }))
    end

    def valid_freshdesk_digest?(options = {})
      current_digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), AdminApiConfig['freshdesk_secret_key'], options[:payload])
      current_digest == options[:digest]
    end

    def decode_jwt_token(payload)
      begin
        JWT.decode(payload, AdminApiConfig['secret_key'], true, { algorithm: 'HS256' }).first
      rescue JWT::VerificationError
        jwt_hash = JWT.decode(payload, AdminApiConfig['old_secret_key'], true, { algorithm: 'HS256' }).first
        Rails.logger.info("[OLD_SECRET_USED] Old Secret used for JWT decode in Fdadmin::Authenticator")
        jwt_hash
      end
    end

    def valid_internal_webhook_secret_key?(secret_key)
      return true if secret_key == AdminApiConfig['internal_webhook_secret_key']
      return false if secret_key != AdminApiConfig['old_internal_webhook_secret_key']
      Rails.logger.info("[OLD_SECRET_USED] Old Secret used in Internal Webhooks")
      true
    end

    def valid_digest?(options)
      current_digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), options[:current_secret], options[:payload])
      return true if current_digest == options[:digest]
      current_digest = OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('sha256'), options[:old_secret], options[:payload])
      return false if current_digest != options[:digest]
      Rails.logger.info("[OLD_HMAC_SECRET_USED] Old Secret used for #{options[:type]}")
      true
    end

    def get_secret_key
      disable_old_secret_flag_present? ? AdminApiConfig['secret_key'] : AdminApiConfig['old_secret_key']
    end

    def get_mkp_secret_key
      disable_old_secret_flag_present? ? AdminApiConfig['mkp_secret_key'] : AdminApiConfig['old_mkp_secret_key']
    end

    def get_kairos_secret_key
      disable_old_secret_flag_present? ? AdminApiConfig['kairos_secret_key'] : AdminApiConfig['old_kairos_secret_key']
    end

    def disable_old_secret_flag_present?
      MemoizeUntil.hour(:disable_old_secret) { BaseRedis.key_exists?(Redis::RedisKeys::DISABLE_OLD_SECRET) }
    end

    def valid_central_webhook_secret_key?(secret_key)
      secret_key == AdminApiConfig['central_webhook_secret_key']
    end
  end
end
