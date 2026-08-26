# frozen_string_literal: true
class OauthHelper
  include Itil::CredentialsConstants

  attr_accessor :oauth2_client, :client_secret, :client_id, :auth_scheme, :client_options

  def initialize(cred_obj, request_type)
    @client_id = cred_obj.dig(:client_id)
    @client_secret = cred_obj.dig(:client_secret)
    token_url = cred_obj.dig(:token_url)
    @client_options = {authorize_url: cred_obj.dig(:auth_url), token_url: token_url, redirect_uri: "https://#{Account.current.full_domain}/api/_/credentials/oauth_callback", scope: cred_obj.dig(:scope)}
    @client_options.merge!({ resource: cred_obj.dig(:scope), client_secret: @client_secret, client_id: @client_id }) if token_url.include?(OFFICE_365_URL)
    @client_options.reject! { |key| key.eql?(:scope) } if token_url.include?(ONDEMAND_URL) && cred_obj.dig(:scope).blank?
    if REQUEST_TYPE[request_type.to_i].present?
      @client_options.merge!(safe_send("apply_#{REQUEST_TYPE[request_type.to_i]}"))
      @client_options[:auth_scheme] = :basic_auth if Account.current.er_oauth_header_fix? && request_type.to_i == INVERTED_REQUEST_TYPE['request_header']
    end
    @oauth2_client = OAuth2::Client.new(@client_id, @client_secret, @client_options)
  end

  def grant_auth_code(grant_params)
    payload = {iss: 'oauth2_callback', exp: (Time.now.to_i + 10.minutes.to_i), preview_code: SecureRandom.hex, credential_meta: SecureRandom.hex }
    BaseRedis.set_key_and_expiry(payload[:credential_meta], grant_params.to_json, 600)
    service_auth_token = JWT.encode(payload, AuthHelper.get_service_secret('oauth2_callback'))
    authorize_url = @oauth2_client.auth_code.authorize_url(state: service_auth_token, redirect_uri: @oauth2_client.options[:redirect_uri], scope: @oauth2_client.options[:scope], prompt: 'consent', access_type: 'offline')
    {type: GRANT_TYPE.invert['auth_code'], redirect_url: authorize_url, preview_code: payload[:preview_code], status_code: 200}
  end

  def grant_client_credential

    # removing extract_access_token and logger from options since they are also passed as proc and class object in payload.
    # This is flagged by certain oauth service like microsoft and raises invalid_user_input error.
    sanitized_options = sanitize_oauth_options(@oauth2_client.options)

    # Merge additional exclusion keys if the token URL matches a provider-specific rule
    provider_exclude_keys = additional_exclude_keys(sanitized_options[:token_url])
    sanitized_options.except!(*provider_exclude_keys)

    Rails.logger.info "OAuth2 client options sanitized successfully: #{sanitized_options.keys}"
    fetch_token_with_retry(sanitized_options, provider_exclude_keys)
  end

  private

  def apply_request_body
    @auth_scheme = :request_body
    {'client_id' => @client_id, 'client_secret' => @client_secret}
  end

  def apply_request_header
    @auth_scheme = :basic_auth
    { headers: {'Authorization' => "Basic #{Base64.strict_encode64("#{@client_id}:#{@client_secret}")}"} }
  end

  def sanitize_oauth_options(options)
    options.except(*DEFAULT_EXCLUDE_KEYS)
  end

  def additional_exclude_keys(token_url)
    return [] if token_url.blank?

    EXCLUDE_KEYS_BY_PROVIDER.each do |provider, keys|
      return keys if token_url.include?(provider)
    end

    []
  end

  def fetch_token_with_retry(sanitized_options, provider_exclude_keys)
    begin
      return get_token(sanitized_options)
    rescue => e
      Rails.logger.error "[OAuth Client Credentials Failed] [with sanitized_options] Account: #{Account.current.id} - #{e.message}\n#{e.backtrace.join("\n")}"

      error_context = {
        # Essential fields
        component: 'oauth_helper',
        operation: 'client_credentials_token',

        # OAuth-specific fields
        token_url: sanitized_options['token_url'] || @client_options['token_url'],
        client_id: @client_id,
        auth_scheme: @auth_scheme,

        # Error details
        error_class: e.class.name,
        error_message: e.message,
        retry_attempt: false,

        # Request context
        sanitized_options: sanitized_options.inspect,
        provider_exclude_keys: provider_exclude_keys.inspect
      }

      new_exception = Workflow::Exceptions::Credential::OAuthTokenError.new(
        "OAuth client credentials initial failure | act_em: #{e.message} | act_ec: #{e.class}"
      )
      new_exception.set_backtrace(e.backtrace)
      NewRelic::Agent.notice_error(new_exception, custom_params: error_context)

      if provider_exclude_keys.empty?
        Rails.logger.info "Retrying with additional excluded keys: #{ON_FAILURE_RETRY_EXCLUDE_KEYS}"
        sanitized_options.except!(*ON_FAILURE_RETRY_EXCLUDE_KEYS)
        begin
          return get_token(sanitized_options)
        rescue => retry_exception
          Rails.logger.error "[OAuth Client Credentials Failed] [Retry with additional exclusions] Account: #{Account.current.id} - #{retry_exception.message}\n#{retry_exception.backtrace.join("\n")}"

          error_context = {
            # Essential fields
            component: 'oauth_helper',
            operation: 'client_credentials_token',

            # OAuth-specific fields
            token_url: sanitized_options['token_url'] || @client_options['token_url'],
            client_id: @client_id,
            auth_scheme: @auth_scheme,

            # Error details
            error_class: retry_exception.class.name,
            error_message: retry_exception.message,
            retry_attempt: true,

            # Request context
            sanitized_options: sanitized_options.inspect,
            provider_exclude_keys: provider_exclude_keys.inspect
          }

          new_exception = Workflow::Exceptions::Credential::OAuthTokenError.new(
            "OAuth client credentials failed | act_em: #{retry_exception.message} | act_ec: #{retry_exception.class}"
          )
          new_exception.set_backtrace(retry_exception.backtrace)
          NewRelic::Agent.notice_error(new_exception, custom_params: error_context)
        end
      else
        Rails.logger.error "[OAuth Client Credentials] [Applying only provider-specific exclusions] Account: #{Account.current.id} - #{e.message}\n#{e.backtrace.join("\n")}"

        error_context = {
          # Essential fields
          component: 'oauth_helper',
          operation: 'client_credentials_token',

          # OAuth-specific fields
          token_url: sanitized_options['token_url'] || @client_options['token_url'],
          client_id: @client_id,
          auth_scheme: @auth_scheme,

          # Error details
          error_class: e.class.name,
          error_message: e.message,
          retry_attempt: false,

          # Request context
          sanitized_options: sanitized_options.inspect,
          provider_exclude_keys: provider_exclude_keys.inspect
        }

        new_exception = Workflow::Exceptions::Credential::OAuthTokenError.new(
          "OAuth client credentials failed (no retry) | act_em: #{e.message} | act_ec: #{e.class}"
        )
        new_exception.set_backtrace(e.backtrace)
        NewRelic::Agent.notice_error(new_exception, custom_params: error_context)
      end
    end

    begin
      opts = sanitized_options.slice(:scope)
      @auth_scheme && (@client_options[:auth_scheme] = @auth_scheme)
      @oauth2_client = OAuth2::Client.new(@client_id, @client_secret, @client_options)
      return get_token(opts)
    rescue => e
      ::Utils::TaggedLogger.info("Exception message = #{e.message} | options = `#{opts}` | auth_scheme = `#{@auth_scheme}`", 'Credentials', 'OAuth2')
      ::Utils::TaggedLogger.info("Exception backtrace = #{e.backtrace}", 'Credentials', 'OAuth2')
      new_exception = Workflow::Exceptions::Credential::OAuthTokenError.new(
        "OAuth client credentials failed (final retry) | act_em: #{e.message} | act_ec: #{e.class}"
      )
      new_exception.set_backtrace(e.backtrace)
      NewRelic::Agent.notice_error(new_exception, custom_params: error_context)
    end

    { type: GRANT_TYPE.invert['client_credential'], data: {}, success: false, status_code: 400 }
  end

  def get_token(sanitized_options)
    response = @oauth2_client.client_credentials.get_token(sanitized_options)

    if response.respond_to?(:token)
      { data: response.to_hash, type: GRANT_TYPE.invert['client_credential'], status_code: 200 }
    else
      { type: GRANT_TYPE.invert['client_credential'], data: {}, success: false, status_code: 400 }
    end
  end
end
