# frozen_string_literal: true
module MailboxValidator
  MAILBOX_TIMEOUT = 15 * 1000 # seconds to milliseconds

  class IdleNotSupportedError < StandardError
  end

  # these are set of error constants returned from email service. Any changes to their error codes/ addition should
  # be made here also to avoid translation errors on the UI.
  MAILTEAM_ERRORS = {
    'CONNECTIVITY_FAILED' => 'connectivity_failed',
    'AUTHENTICATION_FAILURE' => 'authentication_failure',
    'IDLE_NOT_SUPPORTED' => 'idle_not_supported',
    'UNKNOWN_ERROR' => 'unknown_error',
    'TIMED_OUT' => 'timed_out',
    'REFRESH_TOKEN_MISSING' => 'refresh_token_missing',
    'FOLDER_NOT_FOUND' => 'folder_not_found'
  }.freeze

  VERIFY_CUSTOM_MAILBOX_ERRORS = MAILTEAM_ERRORS.merge({'LOGIN_SEND_ERROR' => 'login_send_error', 'SSL_CERTIFICATE_ERROR' => 'ssl_certificate_error', 'SERVER_CONNECTION_ERROR' => 'server_connection_error', 'SELECT_CMD_RESULT_ERROR' => 'select_cmd_result_error', 'SERVICE_UNAVAILABLE' => 'service_unavailable'})

  private

    def verify_mailbox_details_with_service
      if params[:imap_oauth] || params[:smtp_oauth]
        refresh_token = get_refresh_token
        return refresh_token_missing_response if refresh_token.nil?
      end
      imap_verify = verify_imap_details(refresh_token)
      smtp_verify = verify_smtp_details_with_service(refresh_token)
      exception = imap_verify[:exception] || smtp_verify[:exception]
      return exception_occurred_response(exception) if exception
      imap_verified = imap_verify['custom_mailbox_incoming'] ? imap_verify['custom_mailbox_incoming']['Status'].eql?('Success') : true
      smtp_verified = smtp_verify['custom_mailbox_outgoing'] ? smtp_verify['custom_mailbox_outgoing']['Status'].eql?('Success') : true
      verified = imap_verified && smtp_verified
      # for outgoing only case, we will receive imap_mailbox_attributes _destroy as true from UI
      imap_user_name = get_imap_user_name(imap_verify)
      smtp_user_name = get_user_name(smtp_verify['custom_mailbox_outgoing'], params[:email_config][:smtp_mailbox_attributes])
      return { success: verified, msg: '', imap_user_name: imap_user_name, smtp_user_name: smtp_user_name, is_shared_mailbox: get_shared_mailbox(imap_verify) } if verified
      process_error_message(imap_verify, smtp_verify)
    end

    def get_shared_mailbox(imap_verify_response)
      imap_verify_response.dig('custom_mailbox_incoming', 'IsSharedMailbox') || false
    end
    def verify_imap_details(refresh_token)
      return { 'custom_mailbox_incoming' => { 'Status' => 'Success' } } if params[:email_config][:imap_mailbox_attributes][:_destroy].to_bool
      verify_imap_details_with_service(refresh_token)
    end

    def get_imap_user_name(imap_verify)
      return '' if params[:email_config][:imap_mailbox_attributes][:_destroy].to_bool
      get_user_name(imap_verify['custom_mailbox_incoming'], params[:email_config][:imap_mailbox_attributes])
    end

    def get_user_name(verify_response, params)
      verify_response['IsSharedMailbox'] ? verify_response['Username'] : params[:user_name]
    end

    def strip_params
      strip_smtp_mailbox_params
      strip_imap_mailbox_params
    end

    def strip_smtp_mailbox_params
      stripped_value(:smtp_mailbox_attributes, :server_name)
      stripped_value(:smtp_mailbox_attributes, :user_name)
      stripped_value(:smtp_mailbox_attributes, :domain)
    end

    def strip_imap_mailbox_params
      stripped_value(:imap_mailbox_attributes, :server_name)
      stripped_value(:imap_mailbox_attributes, :user_name)
    end

    def stripped_value(mailbox_type, field)
      params.dig(:email_config, mailbox_type, field)&.strip!
    end

    def get_refresh_token
      key_options = { account_id: current_account.id, provider: params[:provider], email: params[:email_config][:reply_email] }
      kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::MAILBOX_AUTH_REDIRECT_OAUTH, key_options))
      kv_store.group = :integration
      app_config = kv_store.get_key
      if app_config.nil?
        @email_config ||= @current_account.all_email_configs.find_by(reply_email: params[:email_config][:reply_email])
        return nil unless @email_config # needed for rspec
        return @email_config.smtp_mailbox ? @email_config.smtp_mailbox.password : nil
        return @email_config.imap_mailbox ? @email_config.imap_mailbox.password : nil # will be needed when incoming only in enabled
      end
      config_hash = JSON.parse(app_config)
      return nil unless config_hash["email"].eql?(params[:email_config][:reply_email])
      config_hash['refresh_token']
    end

    def process_error_message(imap_verify, smtp_verify)
      imap_error, smtp_error = '', ''
      failure_response = { success: false }
      if imap_verify['custom_mailbox_incoming'] && imap_verify['custom_mailbox_incoming']['Status'].eql?('Failure')
        imap_error = "#{translate_error(imap_verify['custom_mailbox_incoming']['Error'], 'IMAP')}</br>"
        failure_response[:imap_error] = get_custom_mailbox_error(imap_verify['custom_mailbox_incoming']['Error']) if Account.current.custom_mailbox_enhancements?
      end
      if smtp_verify['custom_mailbox_outgoing'] && smtp_verify['custom_mailbox_outgoing']['Status'].eql?('Failure')
        smtp_error = translate_error(smtp_verify['custom_mailbox_outgoing']['Error'], 'SMTP')
        failure_response[:smtp_error] = get_custom_mailbox_error(smtp_verify['custom_mailbox_outgoing']['Error']) if Account.current.custom_mailbox_enhancements?
      end
      failure_response[:msg] = "#{imap_error}#{smtp_error}"
      failure_response
    end

    def verify_imap_details_with_service(token = nil)
      imap_params = build_imap_params(
        params[:email_config][:imap_mailbox_attributes],
        params[:email_config][:to_email],
        params[:email_config][:reply_email],
        token
      )
      set_custom_timeout_and_verify(imap_params)
    end

    def verify_smtp_details_with_service(token = nil)
      smtp_params = build_smtp_params(params[:email_config][:smtp_mailbox_attributes], params[:email_config][:reply_email], token)
      set_custom_timeout_and_verify(smtp_params)
    end

    def set_custom_timeout_and_verify(verify_params)
      # allowing to set custom timeout in oauth case as well
      verify_params[:custom_connection_timeout] = get_mailbox_connection_timeout if params[:imap_oauth] || params[:smtp_oauth] || current_account.mailbox_custom_timeout?
      verify_using_service(verify_params)
    end

    def get_mailbox_connection_timeout
      (BaseRedis.get_key(Redis::RedisKeys.key(:mailbox_connection_timeout, Account.current.id)) || MAILBOX_TIMEOUT).to_i
    end

    def build_imap_params(args, to_email, reply_email, token = nil)
      imap = {
        support_email_id: reply_email,
        user_name: args['user_name'],
        server_name: args['server_name'],
        server_port: args['port'],
        delete_from_server: args['delete_from_server'].to_bool,
        use_ssl: args['use_ssl'],
        to_email: to_email,
        folder_list: {
          standard: ['inbox'],
          custom: []
        },
        execute_folder_select: true,
        time_zone: Account.current.time_zone,
        timeout: EMAIL_SERVICE_CONFIG[:timeout],
        password_enc_algorithm: MailboxConstants::ENCRYPTION_ALGORITHAM
      }
      if(params[:imap_oauth])
        imap = set_auth_params(imap, token)
      else
        imap[:password] = args['password']
        imap[:authentication_type] = args['authentication']
      end
      imap[:custom_mailbox_type] = MailboxConstants::MS_GRAPH_API if args['server_name'] == MailboxConstants::MS_GRAPH_URL
      { account_id: Account.current.id, org_id: "", custom_mailbox_incoming: imap }
    end

    def build_smtp_params(args, reply_email, token = nil)
      smtp = {
        support_email_id: reply_email,
        user_name: args['user_name'],
        server_name: args['server_name'],
        server_port: args['port'],
        use_ssl: args['use_ssl'],
        reply_email: reply_email,
        domain: Account.current.full_domain,
        password_enc_algorithm: MailboxConstants::ENCRYPTION_ALGORITHAM
      }
      if(params[:smtp_oauth])
        smtp = set_auth_params(smtp, token)
      else
        smtp[:password] = args['password']
        smtp[:authentication_type] = args['authentication']
      end
      smtp[:custom_mailbox_type] = MailboxConstants::MS_GRAPH_API if args['server_name'] == MailboxConstants::MS_GRAPH_URL
      { account_id: Account.current.id, org_id: "", custom_mailbox_outgoing: smtp }
    end

    def set_auth_params(hash, token = nil)
      hash[:authentication_type] = 'XOAUTH2'
      hash[:password] = token
      if params[:provider].eql?('gmail')
        hash[:email_provider_type] = 'GMAIL'
      else
        hash[:email_provider_type] = 'O365'
      end
      hash
    end

    def verify_using_service(params)
      headers = { 'Authorization' => EMAIL_SERVICE_CONFIG[:token], 'Content-Type' => 'application/json' }
      client = ServiceHelpers::ServiceClient.new(
        headers,
        params.to_json,
        'post',
        "#{EMAIL_SERVICE_CONFIG[:mailbox][:verify_url]}",
        :custom_mailbox
      )
      response = client.make_request
      parsed_response = JSON.parse(response.body)
      Rails.logger.info("Mailbox Verify API Response: #{parsed_response.inspect}")
      return parsed_response
    rescue Circuitbox::OpenCircuitError
      return { exception: "SERVICE_UNAVAILABLE" }
    rescue Circuitbox::ServiceFailureError
      return { 'custom_mailbox_incoming' => { 'Status' => 'Failure', 'Error' => 'TIMED_OUT' } } if params[:custom_mailbox_incoming]
      return { 'custom_mailbox_outgoing' => { 'Status' => 'Failure', 'Error' => 'TIMED_OUT' } }
    rescue => e
      Rails.logger.error("Exception occurred while verifying mailbox : #{e.message}")
      return { exception: "exception_occurred" }
    end

    def refresh_token_missing_response
      failure_response = { success: false, msg: translate_error('REFRESH_TOKEN_MISSING') }
      failure_response.merge!({imap_error: 'refresh_token_missing', smtp_error: 'refresh_token_missing'}) if Account.current.custom_mailbox_enhancements?
      failure_response
    end

    def exception_occurred_response(exp)
      failure_response = { success: false, msg: translate_error(exp) }
      error = get_custom_mailbox_error(exp)
      failure_response.merge!({imap_error: error, smtp_error: error}) if Account.current.custom_mailbox_enhancements?
      failure_response
    end

    def get_custom_mailbox_error(error)
      VERIFY_CUSTOM_MAILBOX_ERRORS[error] || VERIFY_CUSTOM_MAILBOX_ERRORS['UNKNOWN_ERROR']
    end

    def translate_error(error, mailbox = '')
      error = MAILTEAM_ERRORS[error] || MAILTEAM_ERRORS['UNKNOWN_ERROR']
      I18n.t("mailbox.custom_smtp.#{error}", type: mailbox)
    end
end
