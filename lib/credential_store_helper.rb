# frozen_string_literal: true
module CredentialStoreHelper
  include HttpProxyMethods

  # rubocop:disable Metrics/AbcSize
  def sanitize_http_params(http_params)
    args = http_params.except('test_params', 'headers', 'domain').deep_symbolize_keys
    if args[:credential_id].present? && args[:credential_id] != Itil::CredentialsConstants::INLINE_CREDENTIAL
      fetch_credentials(args)
    elsif args[:authentication].present? && args.dig(:authentication, :auth_type) != Itil::CredentialsConstants::INVERT_TYPES['No Auth']
      args.merge!({username: args.dig(:authentication, :auth_key), password: args.dig(:authentication, :auth_value) })
    end
    render_hash = construct_render_hash(http_params[:test_params]) if http_params[:test_params].present?
    render_hash = { 'requester' => User.current, 'system' => { 'queryString' => params[:q] } } if render_hash.blank?
    %w(headers domain).each do |type|
      args[type.to_sym] = resolve_credential_placeholder(render_hash, http_params[type]) if http_params[type].present?
    end
    args[:custom_headers_data] = args[:headers] if args[:headers].present?
    args[:timeout] = ExtLookupFieldsController::EXT_LOOKUP_TIMEOUT
    args
  end
  # rubocop:enable Metrics/AbcSize

  def fetch_credentials(params)
    credential = Account.current.itil_credentials.active_credentials.find_by(id: params[:credential_id])
    return unless credential.present?
    return if credential.credential_type.eql?(Itil::CredentialsConstants::INVERT_TYPES['No Auth'])
    case credential.credential_type
    when Itil::CredentialsConstants::INVERT_TYPES['Basic Auth']
      params.merge!(credential.credential_data_decrypted['credentials'].symbolize_keys!)
    when Itil::CredentialsConstants::INVERT_TYPES['API Key']
      params.merge!({username: credential.credential_data_decrypted.dig('credentials', 'api_key'), password: credential.credential_data_decrypted.dig('credentials', 'api_value')})
    when Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0']
      params.merge!({oauth_token: credential.access_token})
    end
  end

  def from_credential?(cred_hash)
    cred_hash.dig(:credential_id).present? && !cred_hash.dig(:credential_id).eql?(Itil::CredentialsConstants::INLINE_CREDENTIAL)
  end

  def get_auth_details(credential)
    auth_details = {}
    case credential.credential_type
    when Itil::CredentialsConstants::INVERT_TYPES['Basic Auth']
      auth_details.merge!(credential.credential_data_decrypted['credentials'].symbolize_keys!)
      auth_details.merge!({ auth_type: Itil::CredentialsConstants::TYPES[credential.credential_type] })
    when Itil::CredentialsConstants::INVERT_TYPES['API Key']
      auth_details.merge!({ username: credential.credential_data_decrypted.dig('credentials', 'api_key'), password: credential.credential_data_decrypted.dig('credentials', 'api_value'), auth_type: Itil::CredentialsConstants::TYPES[credential.credential_type] })
    when Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0']
      auth_details.merge!({ oauth_token: credential.access_token, auth_type: Itil::CredentialsConstants::TYPES[credential.credential_type] })
    end
    auth_details
  end

  private

  def resolve_credential_placeholder(render_hash, value)
    begin
      if value.is_a?(Hash)
        Liquid::TemplateInFormat.parse_hash(value).render_hash(render_hash)
      else
        Liquid::Template.parse(value.to_s).render(render_hash)
      end
    rescue Liquid::SyntaxError, Liquid::FilterNotFound, Liquid::StandardError => ex
      Rails.logger.error("Exception raised while liquid parsing - resolve_credential_placeholder, error_message: #{ex.message}, error_class: #{ex.class}")
      return ''
    end
  end
end
