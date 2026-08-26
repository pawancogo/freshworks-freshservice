# frozen_string_literal: true
class Channel::Freshdesk::SettingsController < ApiApplicationController
  include ::Freshdesk::IntegrationMethods
  include ::Freshdesk::IncidentHelperMethods

  skip_before_action :check_privilege, only: [:unlink_account, :update_config]
  skip_before_action :load_object
  before_action :verify_auth, only: [:link_account]
  before_action :validate_params, only: [:link_account, :link_fd_account]
  before_action :sanitize_params, only: [:link_account, :link_fd_account, :update_config]
  before_action :validate_fd_domain_exists, only: [:link_fd_account]

  def link_account
    begin
      if install_or_update_application({ fd_domain: params[cname][:fd_domain] })
        @response_data = { success: status, status_code: 200, account_id: current_account.id }
      else
        render_response(false, 400)
      end
      render '/response', status: @response_data[:status_code]
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error linking freshservice account exception - #{e.message}")
      render_errors(nil)
    end
  end

  def unlink_account
    begin
      unlink_integration_acc
      render '/response', status: @response_data[:status_code]
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error while unlinking freshdesk account exception - #{e.message}")
      render_errors(nil)
    end
  end

  # rubocop:disable Metrics/AbcSize, Metrics/PerceivedComplexity
  def link_fd_account
    begin
      domain = params[cname][:fd_domain]
      response = request_client(FD_CONNTECT_URL % {domain: domain}, params[cname], jwt_header(domain)).post
      if response.status.between?(200, 300)
        response_body  = response.body.dig('product_integration')
        integration_id = response_body.dig('id')
        conversation_visibility = response_body.dig('settings', 'freshdesk_conversation_visibility')
        if install_or_update_application({ fd_domain: params[cname][:fd_domain], integration_id: integration_id, fd_conversation_visibility: conversation_visibility })
          render_response(true)
        end
      else
        resp_error = response.body.dig('errors')
        if resp_error.present? && resp_error[0]['message'].eql?('Freshservice integration already enabled') && response.body.dig('errors')[0]['field'].eql?('fd_domain')
          error_code = :already_integrated
        elsif response.body['code'].eql?('invalid_credentials')
          error_code = :invalid_authkey
        end
        @response_data = { success: false, error_message: error_code || '' }
      end
      render '/response', status: response.status
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error while linking freshdesk account exception - #{e.message}")
      render_errors(nil)
    end
  end
  # rubocop:enable Metrics/AbcSize, Metrics/PerceivedComplexity

  def unlink_fd_account
    begin
      config = current_account.freshdesk_account.configs.dig(:inputs)
      domain = config.dig(:fd_domain)
      response = request_client(FD_UNLINK_URL % {domain: domain, id: config.dig(:integration_id)}, {}, jwt_header(domain)).delete
      if response.status.between?(200, 300) || [403, 404].include?(response.status)
        Rails.logger.info(response.body)
        unlink_integration_acc
      else
        Rails.logger.info(response.body)
        render_response(false, 400)
      end
      render '/response', status: @response_data[:status_code]
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error while unlinking freshdesk account exception - #{e.message}")
      render_errors(nil)
    end
  end

  def update_config
    begin
      configs = params[cname].slice(:integration_id, :fd_domain, :fd_conversation_visibility).symbolize_keys
      if install_or_update_application(configs)
        render_response(true, 200)
      else
        render_response(false, 400)
      end
      render '/response', status: @response_data[:status_code]
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error while updating freshdesk config - #{e.message}")
      render_errors(nil)
    end
  end

  def field_mapping
    begin
      config = current_account.freshdesk_account.configs
      @response_data = { field_mapping: fd_field_mapping(config), meta: { fd_ticket_fields: fd_ticket_field_mapping(config), fs_ticket_fields: fs_ticket_field_mapping } }
      render '/response'
    rescue Exception => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.error("Error While fetching field mapping #{e.message}")
      render_errors(nil)
    end
  end

  private

  def install_or_update_application(app_params = {})
    Integrations::Application.install_or_update('freshdesk', current_account.id, app_params)
  end

  def validate_params
    render_error_and_return(:fd_account_linked, 400) if current_account.freshdesk_linked?
    fields = "Freshdesk::Constants::#{action.upcase}_PERMITTED_ATTR".constantize
    params[cname].permit(*fields)
  end

  def validate_fd_domain_exists
    fd_domain = params[cname]&.dig(:fd_domain)
    return log_skip_fd_domain_validation if fd_domain.blank?

    validate_fd_domain_present!(fd_domain)
  end

  def log_skip_fd_domain_validation
    Rails.logger.info('[Freshdesk link_fd_account] Skipping domain validation: fd_domain is blank')
  end

  def validate_fd_domain_present!(fd_domain)
    if fd_domain_exists?(fd_domain)
      log_fd_domain_validation_passed
    else
      log_fd_domain_validation_failed
      render_error_and_return(:fd_domain_not_found, 404)
    end
  end

  def log_fd_domain_validation_passed
    Rails.logger.info("[Freshdesk link_fd_account] Domain validation passed (account_id: #{current_account.id})")
  end

  def log_fd_domain_validation_failed
    Rails.logger.warn("[Freshdesk link_fd_account] Domain validation failed (account_id: #{current_account.id})")
  end

  def fd_domain_exists?(fd_domain)
    domain_host = freshdesk_domain_host(fd_domain)
    digest = domain_validation_digest(FD_CHECK_DOMAIN_BASE_URL, ACCOUNT_VALIDATION_DIGEST)
    request_url = domain_validation_request_url(FD_CHECK_DOMAIN_BASE_URL, domain_host, digest)
    response = request_client(request_url, {}, {}).get
    domain_validation_success?(response, domain_host)
  rescue StandardError => e
    Rails.logger.error("[Freshdesk check_domain] Failed: #{e.message} (account_id: #{current_account.id})")
    false
  end

  def freshdesk_domain_host(fd_domain)
    URI.parse(fd_domain).host.presence || fd_domain
  rescue URI::InvalidURIError
    fd_domain
  end

  def domain_validation_digest(validation_url, digest_key)
    OpenSSL::HMAC.hexdigest(OpenSSL::Digest.new('MD5'), digest_key, validation_url)
  end

  def domain_validation_request_url(validation_url, domain_host, digest)
    "#{validation_url}?domain=#{CGI.escape(domain_host)}&digest=#{digest}"
  end

  def domain_validation_success?(response, domain_host)
    unless response.status.between?(200, 299) && response.body.is_a?(Hash)
      Rails.logger.warn(
        "[Freshdesk check_domain] Validation request failed: domain=#{domain_host} status=#{response.status}"
      )
      return false
    end
    if response.body['domain_exist']
      true
    else
      Rails.logger.info("[Freshdesk check_domain] Domain not valid: #{domain_host}")
      false
    end
  end

  # rubocop:disable Metrics/AbcSize
  def sanitize_params
    if params[cname][:fd_domain].present?
      fd_domain = URI.parse(params[cname][:fd_domain]).scheme
      if fd_domain == nil
        params[cname][:fd_domain] = 'https://' + params[cname][:fd_domain]
      elsif fd_domain == 'http'
        params[cname][:fd_domain] = 'https://' + params[cname][:fd_domain].gsub!('http://', '')
      end
    end
    params[cname].merge!({ domain: current_account.full_domain, account_id: current_account.id }) if current_action?('link_fd_account')
  end
  # rubocop:enable Metrics/AbcSize

  def set_user_from_jwt
    return super unless current_action?('link_account')
    @current_user = token_user
    return @current_user
  end

  def token_user
    user = current_account.all_users.find_by(single_access_token: params[cname][:api_token])
    return user if user && !user.deleted && !user.blocked && user.active?
  end

  def verify_auth
    auth_key = AuthHelper.check_jwt_format(request.headers['Authorization'])
    jwt_valid = AuthHelper.validate_service_token(auth_key) if auth_key.present?
    render_error_and_return(:unauthorized_error, 401) unless jwt_valid.present? && verify_domain
  end

  def render_response(status, status_code = 200 )
    @response_data = { success: status, status_code: status_code }
  end

  def fs_ticket_field_mapping
    fs_ticket_fields = { fields: Account.current.ticket_fields_from_cache.each_with_object({}) { |field, hsh| hsh[field.name] = field.label },
    choices: {priority: TicketConstants.priority_list, status: Helpdesk::TicketStatus.status_names_from_cache(Account.current).to_h} }
    fs_ticket_fields[:choices].merge!({impact: TicketConstants.impact_list, urgency: TicketConstants.urgency_list}) if Account.current.urgency_impact_present?
    fs_ticket_fields
  end

  def fd_field_mapping(config)
    domain = config.dig(:inputs, :fd_domain)
    response = request_client(FD_FIELD_MAP_URL % {domain: domain, id: config.dig(:inputs, :integration_id)}, {}, jwt_header(domain)).get
    response_body = (response.body && response.status.between?(200, 299)) ? response.body : {}
    response_body
  end

  def unlink_integration_acc
    if current_account.freshdesk_account&.destroy
      render_response(true, 200)
    else
      render_response(false, 400)
    end
  end

  # rubocop:disable Metrics/AbcSize
  def fd_ticket_field_mapping(config)
    response_body = {}
    domain = config.dig(:inputs, :fd_domain)
    response = request_client(FD_TICKET_FIELDS % {domain: domain}, {}, jwt_header(domain)).get
    if response.body && response.status.between?(200, 299)
      response_body[:fields] = ({}).tap { |hsh| response.body.each { |field| hsh[field['name']] = field['label'] } }
      response_body[:choices] = ({}).tap { |hsh| response.body.each { |field| hsh[field['name']] = ({}).tap { |choice_hsh| field['choices'].each { |choice| choice_hsh[choice['value']] = choice['label'] } } if field['choices'].present? } }
    end
    response_body
  end
  # rubocop:enable Metrics/AbcSize

  def force_jwt_auth_except_actions
    ::Freshdesk::Constants::USER_SESSION_ACTIONS
  end
end
