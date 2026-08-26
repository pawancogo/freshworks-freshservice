# frozen_string_literal: true
class Itil::Credentials < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService

  self.table_name = 'itil_credentials'
  self.primary_key = :id
  belongs_to :last_updated_user, class_name: 'User', foreign_key: :last_updated_by
  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
  before_save :set_user_id
  after_save :persist_token, if: :oauth2?
  scope :active_credentials, lambda { where(active: true) }
  default_scope { order('updated_at desc') }
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }
  after_commit :update_devops, on: [:update, :destroy]

  xss_sanitize only:[:name], plain_sanitizer: [:name]
  attr_accessor :oauth_token
  include HttpProxyMethods
  include Itil::CredentialsConstants
  include Workspace::ModelMethods

  alias_attribute :title, :name
  alias_attribute :updated_by, :last_updated_by

  central_publishable central_target: :credential, blueprint: Itil::CredentialsBlueprint

  # rubocop:disable Metrics/AbcSize, Style/GuardClause
  def credential_data_decrypted
    value = read_attribute(:credential_data)
    parsed_value = value.is_a?(String) ? JSON.parse(value) : value
    return unless parsed_value.present?
    if credential_type != INVERT_TYPES['No Auth'] && !oauth2?
      token = parsed_value['credentials'][credential_auth_map]
      parsed_value['credentials'][credential_auth_map] = decrypt(token) if token.present?
    elsif oauth2?
      parsed_value['credentials']['client_secret'] = decrypt(parsed_value.dig('credentials', 'client_secret'))
      parsed_value['token']['refresh_token'] = decrypt(parsed_value.dig('token', 'refresh_token')) if parsed_value.dig('token', 'refresh_token').present?
    end
    parsed_value
  end

  def decrypted_cred_data
    parse_value = credential_data_decrypted
    if parse_value&.dig('credentials') && credential_type
      case credential_type
      when Itil::CredentialsConstants::INVERT_TYPES['API Key']
        parse_value['credentials']['api_value'] = ''
      when Itil::CredentialsConstants::INVERT_TYPES['OAuth 2.0']
        parse_value['credentials']['client_secret'] = ''
      when Itil::CredentialsConstants::INVERT_TYPES['Basic Auth']
        parse_value['credentials']['password'] = ''
      when Itil::CredentialsConstants::INVERT_TYPES['Personal Access Token']
        parse_value['credentials']['personal_access_token'] = ''
      end
    else
      parse_value
    end
    parse_value
  end

  def credential_data
    value = read_attribute(:credential_data)
    parsed_value = value.is_a?(String) ? JSON.parse(value) : value
    parsed_value
  end

  def credential_data=(val)
    unless val.nil?
      if credential_type != INVERT_TYPES['No Auth'] && !oauth2?
        token = val['credentials'][credential_auth_map]
        if token.present?
          val['credentials'][credential_auth_map] = encrypt(token)
        else
          val['credentials'][credential_auth_map] = credential_data['credentials'][credential_auth_map] if credential_data&.dig('credentials')&.dig(credential_auth_map).present?
        end
      elsif oauth2?
        val['credentials']['client_secret'] = encrypt(val.dig('credentials', 'client_secret'))
        val['token']['refresh_token'] = encrypt(val.dig('token', 'refresh_token')) if val.dig('token', 'refresh_token').present?
        val['token'].except!('expires_at', 'access_token')
      end
      write_attribute(:credential_data, val.to_json)
    end
  end
  # rubocop:enable Metrics/AbcSize, Style/GuardClause

  def set_user_id
    self.last_updated_by = User.current.id unless User.current.nil?
  end

  def credential_auth_map
    AUTH_MAPPING[credential_type]
  end

  def access_token
    return unless oauth2?
    key = Itil::RedisKeys::OAUTH2_CREDENTIAL % { account_id: Account.current.id, obj_id: id }
    encrypted_access_token = BaseRedis.get_key(key)
    refresh_required = BaseRedis.get_key(Itil::RedisKeys::OAUTH2_REFRESH_REQUIRED % { account_id: Account.current.id })

    if refresh_required.present? || encrypted_access_token.blank?
      Rails.logger.info("OAuth2 token cache miss - #{encrypted_access_token.blank?} - credential_id: #{id}, account_id: #{Account.current.id} and refresh_required: #{refresh_required.present?}")
      refresh_access_token
    else
      Rails.logger.info("OAuth2 token cache hit - credential_id: #{id}, account_id: #{Account.current.id}, ttl: #{BaseRedis.get_expiry(key)}s")
      decrypt(encrypted_access_token)
    end
  end

  def oauth2?
    credential_type == INVERT_TYPES['OAuth 2.0']
  end

  def api_key_auth?
    credential_type == INVERT_TYPES['API Key']
  end

  def persist_token
    return unless oauth_token.dig('access_token').present?
    persist_access_token(id, encrypt(oauth_token.dig('access_token')), oauth_token.dig('expires_at') || oauth_token.dig('expires_in'))
  end

  def persist_access_token(id, token, expiry)
    expiry_seconds = expiry.present? ? (Time.at(expiry).to_i - Time.now.to_i) : DEFAULT_TOKEN_EXPIRY_SECONDS
    key = Itil::RedisKeys::OAUTH2_CREDENTIAL % { account_id: Account.current.id, obj_id: id}
    BaseRedis.set_key_and_expiry(key, token, expiry_seconds )
  end

  def parse_model_changes(changes)
    credential_data = changes.delete(:credential_data)
    old_changes, new_changes = parse_old_and_new_changes(credential_data)
    add_oauth2_changes(changes, old_changes, new_changes) if oauth2?
    add_app_name_change(changes, old_changes, new_changes) if requires_app_name_change?(new_changes)
    changes
  end

  private

  def add_oauth2_changes(changes, old_changes, new_changes)
    changes[:grant_type] = [type_changed_to_oauth?(changes) ? nil : old_changes.dig('credentials', 'grant_type'), new_changes.dig('credentials', 'grant_type')]
    changes[:request_type] = [type_changed_to_oauth?(changes) ? nil : old_changes.dig('credentials', 'req_type'), new_changes.dig('credentials', 'req_type')]
    changes[:scope] = [old_changes.dig('credentials', 'scope'), new_changes.dig('credentials', 'scope')]
  end

  def add_app_name_change(changes, old_changes, new_changes)
    changes[:app_name] = [old_changes.dig('credentials', 'app_name'), new_changes.dig('credentials', 'app_name')]
  end

  def requires_app_name_change?(new_changes)
    (oauth2? || api_key_auth?) && new_changes.dig('credentials', 'app_name').present? && !new_changes.dig('credentials', 'app_name').eql?(Itil::CredentialsConstants::APP_NAME_BLANK)
  end

  def parse_old_and_new_changes(credential_data)
    old_changes = JSON.parse(credential_data[0]) rescue {}
    new_changes = JSON.parse(credential_data[1]) rescue {}
    [old_changes, new_changes]
  end

  def type_changed_to_oauth?(changes)
    changes[:credential_type] && changes[:credential_type].last.eql?(INVERT_TYPES['OAuth 2.0'])
  end


  def update_devops
    return unless Account.current.devops_platform_enabled?
    action = transaction_include_any_action?([:update]) ? :update : :destroy
    DevopsPlatform::Public::CredentialService.new(action, self).execute_devops_credentials_sync
  end

  def refresh_access_token
    begin
      credential = credential_data_decrypted['credentials'].symbolize_keys!
      # Update token_url if it's Adobe Sign
      credential[:token_url] = credential[:token_url].gsub('/token', '/refresh') if credential[:token_url]&.include?('adobesign.com')
      client = OauthHelper.new(credential, credential[:req_type])
      case credential[:grant_type]
      when INVERTED_GRANT['auth_code']
        access_token = OAuth2::AccessToken.from_hash(client.oauth2_client, credential_data_decrypted['token'])
        begin
          new_access_token = access_token.refresh!
        rescue => e
          error_context = {
            # Essential fields
            component: 'credentials',
            operation: 'oauth_refresh',
            credential_id: id,
            credential_name: name,

            # OAuth-specific fields
            app_name: credential[:app_name],
            grant_type: credential[:grant_type],
            token_url: credential[:token_url],
            req_type: credential[:req_type],

            # Error details
            error_class: e.class.name,
            error_message: e.message
          }

          Rails.logger.error "[OAuth Refresh Failed] - #{e.message}\n#{e.backtrace.join("\n")}"
          new_exception = Workflow::Exceptions::Credential::InvalidRefreshToken.new(
            "OAuth refresh failed | act_em: #{e.message} | act_ec: #{e.class}"
          )
          new_exception.set_backtrace(e.backtrace)
          NewRelic::Agent.notice_error(new_exception, custom_params: error_context)
          return
        end
        new_access_token = new_access_token.to_hash if new_access_token.respond_to?(:token)
      when INVERTED_GRANT['client_credential']
        new_access_token = client.grant_client_credential[:data]
      end
      # Updating refresh token returned from oauth server in DB
      if new_access_token.blank?
        Rails.logger.info("#refresh_access_token - new_access_token is not present - acc #{Account.current.id} grant_type - #{credential[:grant_type]}")
        return
      end
      update_tokens(new_access_token)
      persist_access_token(id, encrypt(new_access_token[:access_token]), new_access_token[:expires_at] || new_access_token[:expires_in])
      return new_access_token[:access_token]
    rescue => e
      NewRelic::Agent.notice_error(e)
      Rails.logger.info "Exception in refresh access token:: #{e}"
    end
  end

  def update_tokens(new_access_token)
    parsed_value = credential_data_decrypted
    # Setting to save access token in callback
    @oauth_token = parsed_value['token']
    @oauth_token.merge!({'access_token' => new_access_token[:access_token]})
    @oauth_token.merge!({'expires_at' => new_access_token[:expires_at]}) if new_access_token[:expires_at].present?
    @oauth_token.merge!({'expires_in' => new_access_token[:expires_in]}) if new_access_token[:expires_in].present?
    # Updating refresh token to DB
    parsed_value['token']['refresh_token'] = new_access_token[:refresh_token]
    Sharding.run_on_primary do
      update(credential_data: parsed_value)
    end
  end
  def decrypt(password)
    begin
      super
    rescue OpenSSL::PKey::RSAError
      # handled for JWT decryption
      private_key = OpenSSL::PKey::RSA.new(File.read('config/cert/private.pem'), 'freshserviceprivate')
      JWE.decrypt(password, private_key)
    end
  end

  def encrypt(data)
    begin
      super
    rescue OpenSSL::PKey::RSAError
      # handled for JWT encryption
      public_key = OpenSSL::PKey::RSA.new(File.read('config/cert/public.pem'))
      JWE.encrypt(data, public_key)
    end
  end

  def config_module_type
    'ItilCredentialConfiguration'
  end
end
