# encoding: utf-8
class Integrations::Application < ApplicationRecord 
  self.primary_key = :id
  include Integrations::Constants

  serialize :options, Hash
  has_one :custom_widget, 
    :class_name => 'Integrations::Widget',
    :dependent => :destroy
  belongs_to :account
  
  scope :available_apps, lambda {|account_id|
    where(account_id: [account_id, SYSTEM_ACCOUNT_ID]).order(:listing_order)
  }

  scope :freshplugs, lambda {|account_id| 
    where(account_id: account_id, application_type: Integrations::Constants::FRESHPLUG).includes(:installed_applications)
  }

  has_many :app_business_rules, class_name: 'Integrations::AppBusinessRule', dependent: :destroy

  has_many :installed_applications, class_name: 'Integrations::InstalledApplication', dependent: :destroy

  validates_uniqueness_of :name, scope: :account_id, message: I18n.t('plug_name_validate_uniqueness_msg'), case_sensitive: false

  def to_liquid
    JSON.parse(self.to_json)["application"]
  end

  def oauth_url(hash, app_name = nil, marketplace_v2 = false)
    if self.name == "yammer" || self.name == "cti"
      Liquid::Template.parse(options[:oauth_url]).render({  'account_id' => hash[:account_id], 'portal_id'  => hash[:portal_id]})
    elsif self.name == "pagerduty"
      app_id = AppConfig["pagerduty"][Rails.env]["app_id"] if options[:oauth_url].include?('app_id')
      portal_url = options[:oauth_url].include?('full_domain') ? hash[:full_domain] : hash[:integration_url]
      portal_url << ":3000" if Rails.env.development?
      Liquid::Template.parse(options[:oauth_url]).render({ 'app_id' => app_id, 'account_id' => hash[:account_id], 'full_domain' => portal_url, 'integration_url' => portal_url, 'protocol' => hash[:protocol], 'user_id' => hash[:user_id]})
    elsif name == 'msteams'
      msteams_oauth_url(hash)
    else
      app_config = (USER_SPECIFIC_APPS.include? app_name) ? 
        { 'account_id' => hash[:account_id], 'portal_id' => hash[:portal_id], 'user_id' => hash[:user_id] } :
         { 'account_id' => hash[:account_id], 'portal_id' => hash[:portal_id]}
      AppConfig['integrations_url'][Rails.env] + Liquid::Template.parse(options[:oauth_url]).render(app_config)
    end
  end

  def widget
    if self.freshplug?
      self.custom_widget
    else
      Integrations::NativeWidget.find_by(:application_type, self.application_type)
    end
  end

  def oauth_provider
    case self.name
    when 'google_calendar'
      'google_oauth2'
    else
      self.name
    end
  end

  def freshplug?
    self.account_id != Integrations::Constants::SYSTEM_ACCOUNT_ID && 
    self.application_type == Integrations::Constants::FRESHPLUG
  end

  def user_specific_auth?
    !!self.options[:user_specific_auth]
  end

  def self.install_or_update(app_name, account_id, parameters={})
    app = Integrations::Application.find_by(name: app_name)
    installed_application = Integrations::InstalledApplication.where(application_id: app.id, account_id: account_id).first
    if installed_application.blank?
      installed_application = Integrations::InstalledApplication.new
      installed_application.application = app
      installed_application.account_id = account_id
    end
    installed_application.set_configs(parameters)
    installed_application.save!
    installed_application
  end

  def self.create_and_install(application_params, widget_script, display_in_pages, account)
    custom_app = Integrations::Application.new(application_params)
    app_name = self.nameify(application_params[:display_name])
    custom_app.name = "#{app_name}_#{account.id}"
    custom_app.options = {}
    custom_app.account = account
    custom_widget = Integrations::Widget.new
    custom_widget.name = "#{app_name}_widget_#{account.id}"
    custom_widget.description = ""
    custom_widget.display_in_pages_option = display_in_pages
    custom_widget.script = widget_script
    custom_app.custom_widget = custom_widget
    installed_application = Integrations::InstalledApplication.new
    installed_application.application = custom_app
    installed_application.account = account
    installed_application[:configs] = {}
    if custom_app.save!
      installed_application.application_id = custom_app.id
      installed_application.save
    end
    custom_app
  end

  def system_app?
    self.account_id == SYSTEM_ACCOUNT_ID
  end

  def cti?
    self.application_type == "cti_integration"
  end

  def slack?
    self.application_type == "slack"
  end

  def msteams_oauth_url(hash)
    if msteams_v2_and_freshid_v2_enabled
      WorkspaceStrategies::Helpers::ServiceBot.fetch(:msteams_oauth_url)
    else
      "#{AppConfig['integrations_url'][Rails.env]}#{Liquid::Template.parse(options[:oauth_url]).render({ 'account_id' => hash[:account_id], 'portal_id' => hash[:portal_id], 'user_id' => hash[:user_id] })}"
    end
  end

  private

    def msteams_v2_and_freshid_v2_enabled
      account = Account.current
      account.ms_teams_v2? && account.freshid_org_v2_enabled?
    end

    def self.nameify(name)
      "#{name.strip.gsub(/\s/, '_').gsub(/\W/, '').downcase}" unless name.blank?
    end

end
