class Integrations::InstalledApplication < ApplicationRecord
  include Integrations::AppsUtil
  include Integrations::Jira::WebhookInstaller
  include Redis::PortalRedis
  include Redis::AlertRedis
  include Integrations::Constants
  include SanitizeSerializeValues
  serialize :configs, Hash
  belongs_to :application, :class_name => 'Integrations::Application'
  belongs_to_account
  has_one :service_authentication, :as => :service, :class_name => "ServiceAuthentication", :dependent => :destroy
  has_many :integrated_resources, class_name: 'Integrations::IntegratedResource', dependent: :destroy
  has_many :user_credentials, :class_name => 'Integrations::UserCredential', :dependent => :delete_all  
  has_many :app_business_rules, :class_name =>'Integrations::AppBusinessRule', :dependent => :destroy
  has_many :va_rules, through: :app_business_rules
  has_many :google_accounts, :dependent => :destroy

  before_destroy :before_destroy_customize
  after_destroy :after_destroy_customize
  before_save :before_save_customize
  after_save :after_save_customize
  after_commit :after_commit_customize
  after_create :generate_service_auth, :if => :integration_with_service_auth?
  after_create :after_create_customize
  validates_presence_of :application_id

  include Integrations::AppMarketPlaceExtension

  scope :with_name, lambda { |app_name| 
    joins(:application).where(applications: {name: app_name}).select('installed_applications.*')
  }
  delegate :oauth_url, :to => :application 

  after_save :clear_installed_app_data
  
  after_destroy :delete_pagerduty_integrated_redis_keys
  after_destroy :clear_installed_app_data
  after_destroy :deregister_channels_and_freddy, if: :msteams_integration?
  after_commit :remove_servicebot_mappings, on: :destroy, if: :msteams_integration?
  after_commit :service_bot_slack_register, :create_product_account, on: :create, if: :service_bot_slack?
  after_commit :notify_created_to_freshrelease, on: :create, if: :service_bot_slack_on_bundled_account?
  after_destroy :service_bot_slack_deregister, if: :service_bot_slack?
  after_commit :notify_destroyed_to_freshrelease, on: :destroy, if: :service_bot_slack_on_bundled_account?
  after_commit :service_bot_gchat_register, :create_product_account, on: :create, if: :service_bot_gchat?
  after_destroy :service_bot_gchat_deregister, if: :service_bot_gchat?
  after_create :seed_freshdesk_source, if: :freshdesk?
  after_commit :clear_announcement_sent_flag!, on: :destroy, if: :virtual_agent_app?
  after_commit :call_freddy_sync_bots, on: :create
  after_commit :zoom_deregister, on: :destroy, if: :zoom_app?
  after_commit :enqueue_survey_channel_deactivation_worker, on: :destroy

  class << self
    def freddy_consumers_present?(except: nil)
      Account.current.installed_applications.joins(:application).where("applications.name in (?) ", VirtualAgent::App::NAMES - [except]).exists?
    end
  end

  def name
    application.name
  end

  def to_liquid
    configs[:inputs]
  end

  def set_configs(inputs_hash)
    unless inputs_hash.blank?
      inputs_hash = sanitize_hash_values(inputs_hash)
      self.configs = {} if self.configs.blank?
      self.configs[:inputs] = inputs_hash || {} if self.configs[:inputs].blank?
      password = inputs_hash.delete("password")
      inputs_hash["password"] = encrypt(password) unless password.blank?

      ghostvalue = inputs_hash.delete("ghostvalue")
      inputs_hash["domain"] = inputs_hash["domain"] + ghostvalue unless ghostvalue.blank? or inputs_hash["domain"].blank?
      self.configs[:inputs] = self.configs[:inputs].merge(inputs_hash)
    end
  end

  def native_app?
    self.application.account_id == Integrations::Constants::SYSTEM_ACCOUNT_ID && ( self.application && 
                  [Integrations::Constants::HIDDEN, Integrations::Constants::FRESHPLUG].exclude?(self.application.application_type))
  end

  def is_freshplug?
    self.application && self.application.freshplug?
  end

  def office_365_app?
    application.name.eql?('office365')
  end

  def method_missing(meth_name, *args, &block)
    matched = /configs([^_]*)_([^=]*)(=?)/.match(meth_name.to_s)
    if matched.blank?
      super
    else
      input_key = matched[2]
      self.configs = {} if self.configs.blank?
      self.configs[:inputs] = {} if self.configs[:inputs].blank?
      if matched[3] == "="
        val = matched[1].blank? ? args[0] : self.send(matched[1], args[0])
        self.configs[:inputs][input_key] = val
      else
        matched[1].blank? ? self.configs[:inputs][input_key] : self.send(matched[1], self.configs[:inputs][input_key])
      end
    end
  end

  def user_access_token(current_user_id)
    user_cred = user_credentials.where(user_id: current_user_id).first
    return user_cred.auth_info['oauth_token'] if user_cred and user_cred.auth_info
  end

  def user_registered_email(current_user_id)
    user_cred = user_credentials.where(user_id: current_user_id).first
    return user_cred.auth_info['email'] if user_cred and user_cred.auth_info
  end

  def generate_jwt_token
    payload = {'id' => self.service_authentication.id}
    secret = self.service_authentication.secret
    JWT.encode payload, secret, 'HS256'
  end

  private
    def encrypt(data)
      begin
        unless data.nil?
          if self.configs_encryptiontype == "md5"
            return Digest::MD5.hexdigest(data)
          else
            public_key = OpenSSL::PKey::RSA.new(File.read("config/cert/public.pem"))
            Base64.encode64(public_key.public_encrypt(data))
          end
        end
      rescue Exception => e
        Rails.logger.error("Error encrypting password for the installed application. #{e.message}")
      end
    end

    def decrypt(data)
      unless data.nil?
        private_key = OpenSSL::PKey::RSA.new(File.read("config/cert/private.pem"), "freshserviceprivate")
        private_old_key = OpenSSL::PKey::RSA.new(File.read("config/cert/private_old.pem"), "freshprivate")
        begin
          private_key.private_decrypt(Base64.decode64(data))
        rescue
          private_old_key.private_decrypt(Base64.decode64(data))
        end
      end
    end

    def before_save_customize
      execute_custom_clazz(:before_save)
    end

    def after_save_customize
      execute_custom_clazz(:after_save)
    end

    def after_commit_customize
      execute_custom_clazz(:after_commit)
    end

    def before_destroy_customize
      execute_custom_clazz(:before_destroy)
    end

    def after_destroy_customize
      execute_custom_clazz(:after_destroy)
    end

    def execute_custom_clazz(action)
      return if self.application.blank?
      as = self.application.options[action]
      unless as.blank?
        execute(as[:clazz], as[:method], self)
      end
    end

    def remove_servicebot_mappings
      account.servicebot_mappings.destroy_all
    end

    def after_create_customize
      execute_custom_clazz(:after_create)
    end

    def clear_installed_app_data
      key = MemcacheKeys.key(:installed_apps, self.account_id)
      MemcacheKeys.delete_from_cache(key)
    end

    def integration_with_service_auth?
      SERVICE_AUTH_APPS.include?(self.application.name)
    end

    def generate_service_auth
      self.build_service_authentication({:account_id => self.account_id, :secret => SecureRandom.uuid}).save!
    end

    def delete_pagerduty_integrated_redis_keys
      return unless self.application.name == APP_NAMES[:pagerduty]
      mapped_data = self.integrated_resources
      mapped_data.each do |map_data|
        redis_key = Redis::RedisKeys.multi_key(:pagerduty_resolved,self.account.id,map_data.local_integratable_id)
        remove_others_redis_key(redis_key)
      end
    end

    def msteams_integration?
      application.name == 'msteams'
    end

    def service_bot_slack?
      application.name.eql? 'service_bot_slack'
    end

    def service_bot_gchat?
      application.name.eql? 'service_bot_gchat'
    end

    def zoom_app?
      application.name.eql?('zoom')
    end

    def service_bot_slack_on_bundled_account?
      service_bot_slack? && account.fr_pm_enabled?
    end

    def deregister_channels_and_freddy
      Rails.logger.info("Enqueue msteams delete, config: #{configs}")
      SidekiqWorker.enqueue(ServiceBot::RegistrationWorker, {action: :uninstall, configs: configs})
    end

    def service_bot_slack_register
      SidekiqWorker.enqueue(ServiceBot::FreddyRegisterWorker, application_name: application.name)
    end

    def service_bot_gchat_register
      SidekiqWorker.enqueue(ServiceBot::FreddyRegisterWorker, application_name: application.name)
    end

    def notify_created_to_freshrelease
      SidekiqWorker.enqueue(ServiceBot::SlackNotifyFreshreleaseWorker, {single_access_token: User.current.single_access_token, event: 'collab_app_installed'})
    end

    def notify_destroyed_to_freshrelease
      SidekiqWorker.enqueue(ServiceBot::SlackNotifyFreshreleaseWorker, {single_access_token: User.current.single_access_token, event: 'collab_app_uninstalled'})
    end

    def service_bot_slack_deregister
      SidekiqWorker.enqueue(ServiceBot::ChannelDeregisterWorker, configs: configs, channel: :slack)
    end

    def service_bot_gchat_deregister
      SidekiqWorker.enqueue(
        ServiceBot::ChannelDeregisterWorker,
        configs: configs,
        channel: :gchat,
        application_name: 'service_bot_gchat'
      )
    end

    def zoom_deregister
      SidekiqWorker.enqueue(Integrations::ZoomDeregisterWorker, channel_id: configs[:inputs][:channel_id]) if configs.dig(:inputs, :channel_id)
    end

    def freshdesk?
      application.name&.eql?("freshdesk")
    end

    def seed_freshdesk_source
      return if Helpdesk::TicketSource.find_by(value: :freshdesk)
      freshdesk_source = Helpdesk::TicketSource.new( { value: 'freshdesk'} )
      freshdesk_source.choice_id = TicketConstants::SOURCE_KEYS_BY_TOKEN[:freshdesk]
      freshdesk_source.default = true
      freshdesk_source.field_type = Itil::FieldChoice::FIELD_TYPE[:ticket_source]
      freshdesk_source.position = Account.current.ticket_sources.maximum(:position).to_i + 1
      freshdesk_source.save!
    end

    def clear_announcement_sent_flag!
      VirtualAgent::App.clear_annoucement_sent! unless Integrations::InstalledApplication.freddy_consumers_present?(except: name)
    end

    def virtual_agent_app?
      name.in?(VirtualAgent::App::NAMES)
    end

    def create_product_account
      IntegrationServices::Services::Freshconnect::CreateProductAccount.new.call
    end

    def call_freddy_sync_bots
      return unless msteams_integration?
      account.freddy_sync_bots
    end

    def enqueue_survey_channel_deactivation_worker
      return unless csat_survey_apps? && Account.current.csat_survey_serv?

      SidekiqWorker.enqueue(Csat::SurveyTriggerChannelDeactivationWorker, channel: name)
    end

    def csat_survey_apps?
      %w[service_bot_slack msteams].include?(name)
    end
end
