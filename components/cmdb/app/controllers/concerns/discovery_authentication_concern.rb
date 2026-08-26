# frozen_string_literal: true
module DiscoveryAuthenticationConcern
  extend ActiveSupport::Concern
  include Cmdb::Discovery::Constants

  def agent_registration_privilege(os_type)
    error = authenticate('agent', os_type)
    head :ok if error.present?
  end

  def probe_registration_privilege
    error = authenticate('probe', 'windows')
    render json: { success: false, error_code: Cmdb::Client::DiscoveryErrors::ERROR_CODES_BY_KEY[:other_exceptions], errors: "error while authenticating - #{error.message}" } if error.present?
  end

  def authenticate(discovery_tool, os_type)
    begin
      registration_key = request.headers['RegistrationKey']
      payload = JWT.decode(registration_key, discovery_register_secret_cache(discovery_tool))
    rescue => ex
      error = ex
      begin
        log_decoding_with_secret_v1(discovery_tool, ex)
        error = nil
        payload = JWT.decode(registration_key, current_account.registration_key_secret(discovery_tool.to_sym))
      rescue => e
        error = e
      end unless account.discovery_registration_secret_v2?
    end
    error = JWT::VerificationError.new('Signature verification failed') if error.nil? && os_type.eql?('windows') && epoch_miss_match_in_jwt_payload?(payload, discovery_tool)
    Rails.logger.info("discovery #{discovery_tool} registration failure - #{error.message}") and return error if error.present?
  end

  def log_decoding_with_secret_v1(discovery_tool, exception_on_decode_with_secrect_v2)
    acc_id = current_account.id
    log_msg = "Service Auth jwt decode failed with the error - #{exception_on_decode_with_secrect_v2.message}, proceeding with constant"
    Rails.logger.error(log_msg)
    FsLogger.discovery(discovery_tool.eql?('agent') ? "id:#{Digest::SHA1.hexdigest(params[:serial_number])}, ver:#{params[:version]}, acc:#{acc_id}, type:SA, os_type:#{params[:type]}, error_code:403, data:#{log_msg}" : "id:#{Digest::SHA1.hexdigest(params[:probe][:serial_number])}, ver:#{params[:probe][:version]}, acc:#{acc_id}, type:P, os_type:#{params[:probe][:host_os]}, error_code:403, data:#{log_msg}")
  end

  def discovery_register_secret_cache(type)
    key = MemcacheKeys.multi_key(:discovery_registration, Account.current.id, type )
    MemcacheKeys.fetch(key) do
      Account.current.service_authentications.find_by(service_type: type).secret
    end
    rescue
      raise "not able to find service_authentication with type: #{type} for the account #{Account.current.id}"
  end

  def epoch_miss_match_in_jwt_payload?(payload, discovery_tool)
    registration_token_regenerated?(discovery_tool) && payload[0]['reg_key_regenerated_epoch'] != registration_token_regenerated_epoch(discovery_tool)
  end

  def registration_token_regenerated?(discovery_tool)
    current_account.account_additional_settings_from_cache.additional_settings.key?(registration_token_regenerated_epoch_key(discovery_tool))
  end

  def registration_token_regenerated_epoch(discovery_tool)
    current_account.account_additional_settings_from_cache.additional_settings[registration_token_regenerated_epoch_key(discovery_tool)]
  end

  def registration_token_regenerated_epoch_key(discovery_tool)
    discovery_tool.to_s.eql?('agent') ? REG_TOKEN_REGENERATED_EPOCH_KEYS_IN_ACCOUNT_ADDITIONAL_SETTINGS[:windows_agent] : REG_TOKEN_REGENERATED_EPOCH_KEYS_IN_ACCOUNT_ADDITIONAL_SETTINGS[:probe]
  end
end
