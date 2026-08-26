class Portal < ApplicationRecord
  self.primary_key = :id
  self.ignored_columns = %w(elb_dns_name)

  belongs_to_account

  HEX_COLOR_REGEX = /^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$/
  API_V1_DEPRECATION_REGEX = %r{^(?!.*href)(?!.*\/api\/v2)(?!.*support).*\/(itil|cmdb|catalog|helpdesk\/tickets|agents|solution\/categories|ticket_fields)(?=.*\.json).*}
  DEFAULT_SSO_OPTIONS = { login_url: "", logout_url: "", sso_type: :none, cert_fingerprint: "" }.freeze
  PORTAL_CONFIG_FEATURES = [:open_solutions, :anonymous_tickets, :signup_link, :auto_suggest_solutions,
                            :portal_requester_search, :request_for_change].freeze

  CENTRAL_MODEL_CHANGES_EXCLUDED_KEYS = %i[shared_secret version_id].freeze
  serialize :preferences, Hash

  concerned_with :freshid_methods
  include ::Portal::FreshidMethods
  include ::UtilityConcerns::CentralService

  attr_accessor :map_product_workspace_ids, :unmap_product_workspace_ids, :skip_sync, :skip_logout_out
  xss_sanitize  only: [:name,:language], plain_sanitizer: [:name,:language]
  validates_uniqueness_of :portal_url, allow_blank: true, allow_nil: true
  validates_format_of :portal_url, with: %r"\A(?!.*\.#{Helpdesk::HOST[Rails.env.to_sym]}\z)[/\w\.-]+\z",
    allow_nil: true, allow_blank: true, if: :validate_portal_url_format?
  validates_inclusion_of :language, in: Language.all_codes, if: :language_changed?
  validate :validate_preferences, :valid_sso_options?
  before_create :generate_secret_token
  after_create :create_shard_mapping, :create_template
  after_commit :enable_portal_designer_on_create!, on: :create
  before_update :backup_changes
  before_update :backup_portal_changes , if: :main_portal
  before_update :backup_workspace_ids
  after_update :update_shard_mapping
  after_commit :delete_module_names_file, on: :update, if: :main_portal_language_changes?
  after_commit :update_users_language, on: :update, if: :main_portal_language_changes?
  after_commit :clear_portal_cache, on: [:update, :destroy]
  after_commit :update_cname_to_freshid, on: :update, if: :update_freshid?
  after_commit :update_cname_to_workato, on: :update, if: :update_workato?
  after_commit :update_cname_to_freshrelease, on: :update
  after_commit :update_cname_to_service_bot_consumers, on: :update, if: :main_portal_url_changed?
  after_commit :update_portal_details_in_oncall, on: :update, if: :main_portal_name_changed?
  after_commit :update_citadel_portal_domains, on: [:create, :update], if: :saved_change_to_portal_url?
  before_save :reset_sso_options, unless: :sso_enabled?
  before_save :sanitize_sso_options, if: [:sso_options_changed?, :sso_enabled?]
  before_destroy :backup_changes
  before_destroy :backup_workspace_ids
  after_destroy :remove_domain_mapping, :update_citadel_portal_domains
  after_destroy :remove_custom_domain_from_global, if: -> { Fdadmin::ApiCalls.non_global_pods? }

  before_create :update_custom_portal, unless: -> { main_portal || AccountSignup::SignupHelper.local_signup_enabled? }
  after_create :after_update_custom_portal, unless: :main_portal
  before_update :update_custom_portal
  after_save :add_default_login_config
  after_save :update_freshid_portal, if: [:freshid_phase3_check?, :update_freshid_check?]
  after_destroy :delete_portal_updates, if: :freshid_phase3_check?

  after_commit :process_freshid_migration, if: :handle_freshid?

  before_validation :format_portal_url
  validate :create_cert, if: :validate_cert_request_needed?
  after_save :enqueue_ssl_status_poller, if: :cert_request_needed?
  after_commit :delete_cert, on: :update, if: :portal_url_changes?
  after_destroy :delete_cert

  after_commit :add_msp_client_mapping, if: :main_portal, on: :create
  after_commit_for_account :logout_user_sessions, mode: :msp
  after_commit_for_account :enqueue_folder_portal_access_unmap_worker, mode: :itsm, on: :destroy

  after_commit_for_account :sync_main_portal_to_fid, mode: :itsm, on: :create, if: -> { !Account.current.aloha_signup? && main_portal? }
  before_validation :capture_central_snapshot, prepend: true

  include Mobile::Actions::Portal
  include Cache::Memcache::Portal
  include Redis::OthersRedis
  include Redis::PortalRedis
  include ::SupportPortalCacheUpdation
  include FreshreleaseConfig
  include ::FreshidConcerns::Syncable

  central_publishable central_target: :portal, blueprint: PortalBlueprint

  has_one :logo, -> { where(description: 'logo') },
    as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy

  has_one :fav_icon, -> { where(description:'fav_icon') },
    as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy

  has_one :template, class_name: 'Portal::Template'

  has_one :login_config, class_name: 'Portal::LoginConfig', dependent: :destroy, inverse_of: :portal

  has_many :portal_solution_categories, -> { order(:position) },
    class_name: 'PortalSolutionCategory', foreign_key: :portal_id, dependent: :delete_all

  has_many :folder_accesses, -> { where(visible_type: PortalAccess::VISIBLE_TYPES[:folder]) },
    class_name: 'PortalAccess', foreign_key: :portal_id, dependent: :destroy, inverse_of: :portal

  has_many :solution_folders, through: :folder_accesses,
    source: :visible, source_type: PortalAccess::VISIBLE_TYPES[:folder]

  belongs_to :department, class_name: 'Itil::Department'
  has_one :primary_email_config, class_name: 'EmailConfig', through: :department

  has_many :monitorships, dependent: :nullify

  # rubocop:disable all
  has_many :workspace_shared_settings, -> (portal) {
    where(setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal], setting_id: portal.id)
  }, foreign_key: :setting_id, dependent: :destroy

  has_many :workspaces, through: :workspace_shared_settings, source: :workspace

  has_one :whitelisted_ip, dependent: :destroy, inverse_of: :portal

  has_many :solution_categories, -> {
    if ::Account.current.multiple_portals_itsm_enabled?
      # bypass portal_id scoping -- return all account categories
      unscope(where: :portal_id).order("portal_solution_categories.position")
    else
      order("portal_solution_categories.position")
    end
  },
  class_name: 'Solution::Category', through: :portal_solution_categories

  delegate :friendly_email, to: :department, allow_nil: true
  has_one :current_version, -> (portal) {
    where(id: portal.version_id)
  }, foreign_key: :portal_id, class_name: 'Portal::Version', dependent: :destroy, inverse_of: :portal
  has_many :versions, class_name: 'Portal::Version', dependent: :destroy, inverse_of: :portal
  scope :exclude_main_portal, -> { where(main_portal: false) }

  APP_CACHE_VERSION = 'FS01AC64'
  
  SIDEKIQ_PAYLOAD_FOLDER_ID_LIMIT = 500
  accepts_nested_attributes_for :whitelisted_ip, update_only: true
  accepts_nested_attributes_for :login_config, update_only: true

  MIGRATION_STATUS_MAP = {not_verified: 0, matched: 1, verified: 2, not_matched: 3}.deep_freeze


  DEFAULT_ATTRIBUTES = {
    configs: {
      signup_link: true,
      anonymous_tickets: true,
      open_solutions: true,
      auto_suggest_solutions: true,
      portal_requester_search: false
    },
    preferences: {
      logo: '',
      fav_icon: '',
      tab_color: '#12344D',
      logo_link: ''
    }
  }.with_indifferent_access.freeze

  DEFAULT_ITSM_PORTAL_CONFIG_ATTRIBUTES = DEFAULT_ATTRIBUTES.deep_dup.tap do |attrs|
      attrs[:preferences].except!(:logo, :fav_icon)
    end.with_indifferent_access.freeze

  def logo_attributes=(icon_attr)
    resp = handle_icon 'logo', icon_attr
    clear_url_cache_for('v11', 'logo') if resp
    resp
  end

  def fav_icon_attributes=(icon_attr)
    resp = handle_icon 'fav_icon', icon_attr
    clear_url_cache_for('v12', 'fav_ico') if resp
    resp
  end

  def login_config=(login_config_attr = {})
    self.login_config_attributes = {
      login_type: login_config_attr[:type],
      login_configs: login_config_attr[:configs]
    }
  end
 # As wemoved to IAM Role based temp credentails approach to access S3, the URL generated by using those temp credentials
 # will be expired when the temp credentials are rotated/refreshed. Expiry 7.days will not be effective if temp credentials are rotated.
  def logo_url_from_cache
    @portal_logo_url ||= begin
      logo_obj = MemcacheKeys.fetch(["v11", "portal", "logo", self]) { logo || WorkspaceStrategies::Helpers::Portal.fetch(:cdn_logo_url)}
      logo_obj.is_a?(Helpdesk::Attachment) ? CloudAdapter::Storage.url_for(logo_obj.content.path(:logo), logo_obj.content.bucket_name,
        expires_in: 7.days.to_i, secure: true) : logo_obj
    end
  end

  def workspaces_count
    workspaces.count
  end

  def it_like_workspaces_count
    workspaces.select(&:non_global_it_like_template?).count
  end

  # First draft workspace mapped to this portal (by position). Only agents can access draft workspaces.
  def first_mapped_draft_ws_for_agent
    return unless User.current&.agent?

    accessible_ws_ids = User.current.accessible_workspace_ids
    workspaces.where(state: Workspace::Constants::WORKSPACE_STATE[:draft], display_id: accessible_ws_ids).order_by('position').first
  end

  def first_mapped_ws
    active = if primary_workspace_mapped?
      account.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
    else
      workspaces.where(state: Workspace::Constants::WORKSPACE_STATE[:active]).order_by('position').first
    end

    active || first_mapped_draft_ws_for_agent
  end

  # First IT template draft workspace mapped to this portal. Only agents can access draft workspaces.
  def first_mapped_draft_it_like_ws_for_agent
    return unless User.current&.agent?

    accessible_ws_ids = User.current.accessible_workspace_ids
    workspaces
      .select { |ws|
        accessible_ws_ids.include?(ws.display_id) &&
          ws.non_global_it_like_template? &&
          (ws.state == Workspace::Constants::WORKSPACE_STATE[:draft])
      }
      .min_by(&:position)
  end

  def first_mapped_it_like_ws
    return account.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID] if primary_workspace_mapped?

    active = workspaces
      .select { |ws| ws.non_global_it_like_template? && (ws.state == Workspace::Constants::WORKSPACE_STATE[:active]) }
      .min_by(&:position)

    active || first_mapped_draft_it_like_ws_for_agent
  end

  def first_mapped_ws_id
    first_mapped_ws&.display_id
  end

  def atleast_one_accessible_ws_mapped?
    first_mapped_ws.present?
  end

  def atleast_one_accessible_it_like_ws_mapped?
    first_mapped_it_like_ws.present?
  end

  def only_one_ws_mapped?
    (workspaces_count == 1 && !global_workspace_mapped?) || Workspace.single_workspace_mode
  end

  def msp_client
    @msp_client ||= workspaces.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID)
  end

  def favicon_url_from_cache
    @portal_favicon_url ||= begin
      fav_icon_obj = MemcacheKeys.fetch(["v12", "portal", "fav_ico", self]) { fav_icon || WorkspaceStrategies::Helpers::Portal.fetch(:cdn_favicon_url) }
      fav_icon_obj.is_a?(Helpdesk::Attachment) ? CloudAdapter::Storage.url_for(fav_icon_obj.content.path(:fav_icon),
        fav_icon_obj.content.bucket_name, :expires_in => 7.days.to_i, :secure => true) : fav_icon_obj
    end
  end
  alias_method :fav_icon_url, :favicon_url_from_cache

  def clear_url_cache_for(item, type)
    key = ActiveSupport::Cache.expand_cache_key([item, "portal", type, self])
    MemcacheKeys.delete_from_cache(key) if key
  end

  def has_solution_category? category_id
    return accessible_solution_categories.from_portal_workspaces.where(id: category_id).exists? if
    ::Account.current.multiple_portals_itsm_enabled?
    
    return true unless accessible_portal_solution_categories.find_by(solution_category_id: category_id).nil?
  end

  def accessible_solution_categories
    return solution_categories unless ::Account.current.multiple_portals_itsm_enabled?

    solution_categories_by_portal_folder_access 
  end
  

  def solution_categories_by_portal_folder_access
    all_mode = ::Solution::Folder.portal_access_modes[:all]

    ::Solution::Category
      .joins(:folders)
      .where(
        "solution_folders.portal_access_mode = :mode OR solution_folders.id IN (:ids)",
        mode: all_mode,
        ids: folder_accesses.select(:visible_id)
      )
      .distinct
  end

  def recent_articles
    articles = main_portal ? account.published_primary_articles.newest(10) :
      account.solution_articles.articles_for_portal(self).visible.newest(10)
    return articles if Solution::Language.current_language.nil?
    translated_articles = account.solution_articles.where(parent_id: articles.map(&:id)).translated_articles(Solution::Language.current_language)
    translated_articles.each do |article|
      index = articles.index { |primary_article| primary_article.id == article.parent_id }
      articles[index] = article if index
    end
    articles
  end

  #Yeah.. It is ugly.
  def ticket_fields(additional_scope: :all, workspace: Account.current)
    workspace.ticket_fields_scoper.includes(:nested_ticket_fields).send(additional_scope)
  end

  def ticket_fields_only(scope: :all, workspace: Account.current)
    workspace.ticket_fields_only_scoper.includes(:nested_ticket_fields).send(scope)
  end

  def rfc_groups
    configs.key?(:change_request_group_ids) ? configs[:change_request_group_ids] : Account.current.account_additional_settings_from_cache.additional_settings[:change_request_group_ids]
  end
  #Used only in UI, if new page is opened, need to have data as per the figma.
  def portal_rfc_groups
    if Account.current.mee_multiple_portals_erm? && !self.persisted?
      return Account.current.account_additional_settings_from_cache.additional_settings[:change_request_group_ids]
    end
    rfc_groups
  end

  def ticket_fields_with_nested_fields(field_types = [], workspace = Account.current)
    return ticket_fields(workspace: workspace) if !Account.current.component_pagination?
    fields = workspace.ticket_fields_only_scoper
    cached_picklist_flag = Account.current.cache_ticket_picklists?
    preload_assoc = Set.new
    preload_field_types = [:nested_field, :default_category, :default_ticket_type].concat(field_types)
    preload_fields = fields.each_with_object([]) do |field, field_arr|
      field_arr << field if preload_field_types.include?(field.field_type.to_sym)
      preload_assoc << :nested_ticket_fields if %w(default_category nested_field).include?(field.field_type)
      preload_assoc << :picklist_values if %w(custom_dropdown custom_multi_select_dropdown default_ticket_type default_category nested_field).include?(field.field_type) && !cached_picklist_flag
    end
    ActiveRecord::Associations::Preloader.new(records: Array(preload_fields), associations: preload_assoc.to_a).call if preload_fields.present?
    fields
  end

  def optimised_ticket_fields_scoper(scope: :all, workspace: Account.current)
    Account.current.cache_ticket_picklists? ? ticket_fields_only(scope: scope, workspace: workspace) : ticket_fields(additional_scope: scope, workspace: workspace)
  end

  def customer_editable_ticket_fields(workspace: Account.current)
    workspace.optimised_ticket_fields_scoper.customer_editable
  end

  def get_sso_config(id, valid_sso, selected_sso = nil)
    return if !account.freshid_org_v2_enabled? || id.blank? || valid_sso.blank?
    valid_sso.each { |sso_config| selected_sso = sso_config if sso_config[:id] == id }
    selected_sso
  end

  def get_module_data(auth_config)
    return if auth_config.blank?
    auth_modules = []
    (auth_config.dig(:auth_details, 'modules') || []).each do |auth_module|
      next if !auth_module['enabled'] || %w[PASSWORD GOOGLE MAGICLINK].include?(auth_module&.dig('type'))
      auth_modules << { id: auth_module['id'], uri: auth_module['config']['ui_redirect_uri'], display_name:  auth_module['config']['display_name'] || auth_module['config']['sso_title']}
    end
    auth_modules
  end

  def change_fields_from_cache(with_content: false, workspace: Account.current)
    workspace.change_fields_from_cache(with_content)
  end

  def layout
    self.template.layout
  end

  def to_liquid
    @portal_drop ||= (PortalDrop.new self)
    # PortalDrop.new self
  end

  def check_more_sso_configured_for_portal(auth_config)
    other_auth_module_configured = false
    count = 0
    auth_config.dig(:auth_details, 'modules').each do |auth_module|
      if auth_module['enabled']
        if %w[PASSWORD GOOGLE MAGICLINK].include?(auth_module.dig('type'))
          other_auth_module_configured = true
        elsif Freshid::ControllerMethods::SSO_AUTH_MODES.include?(auth_module.dig('type'))
          count += 1
        end
      end
      break if(other_auth_module_configured || count > 1)
    end
    return (other_auth_module_configured || count > 1) ? true : false
  end

  def host
    portal_url.blank? ? account.full_domain : portal_url
  end

  def get_cname_logout_hd
    portal_url.blank? ? nil : Account.current.full_domain
  end

  def check_post_logout_redirect_flag
    Account.current.freshid_post_logout_redirect?
  end

  def full_url
    "#{url_protocol}://#{host}"
  end

  def ssl_enabled?
    portal_url.blank? ? account.ssl_enabled : ssl_enabled
  end

  def portal_name
    name
  end

  # used in sencha app
  def logo_url
    CloudAdapter::Storage.url_for(logo.content.path(:logo), logo.content.bucket_name, expires_in: 7.days.to_i, secure: true) unless logo.nil?
  end

  def linkback_url
    preferences['logo_link']
  end

  def linkback_url=(url)
    preferences['logo_link'] = url
  end

  def contact_info
    preferences['contact_info']
  end

  def contact_info=(contact_no)
    preferences['contact_info'] = contact_no
  end

  def theme_selected?
    theme_id.present?
  end

  def theme_id
    preferences['theme_id']
  end

  def cache_prefix
    "#{APP_CACHE_VERSION}/v#{cache_version}/#{language}/#{self.id}"
  end

  def make_current
    Thread.current[:portal] = self
  end

  def preview?
    User.current&.privilege?(:admin_tasks) && get_portal_redis_key(portal_preview_key)
  end

  def preview!(preview_url: nil)
    set_portal_redis_key(portal_preview_key, true)
    set_portal_redis_key(preview_url_key, preview_url) if preview_url
  end

  def clear_preview!
    remove_portal_redis_key(portal_preview_key)
    remove_portal_redis_key(preview_url_key)
  end

  def clear_preview_and_try_it_out!
    clear_preview!
    remove_portal_redis_key(try_it_out_key)
  end

  def try_it_out?
    User.current&.privilege?(:admin_tasks) && BaseRedis.sismember?(try_it_out_key, User.current.id) && account.features_included?(:layout_customization)
  end

  def try_it_out!
    BaseRedis.sadd(try_it_out_key, User.current.id)
  end

  def clear_try_it_out!
    BaseRedis.srem(try_it_out_key, User.current.id)
  end

  def clear_all_try_it_out!
    BaseRedis.del(try_it_out_key)
  end

  class << self

    def current
      Thread.current[:portal]
    end

    def reset_current
      Thread.current[:portal] = nil
    end
    alias_method :reset_current_portal, :reset_current

    # Sets Thread.current[:portal] from +host+ for +account+ using the same rules as
    # SubscriptionSystem#retrieve_current_account (Portal.fetch_by_url, then full_domain + main portal + Redis guard).
    def make_current_from_request_host!(account, host)
      return if account.blank? || host.blank?

      if (portal = fetch_by_url(host))&.account_id == account.id
        portal.make_current
        return
      end

      return unless Account.fetch_by_full_domain(host)&.id == account.id

      main_portal = account.main_portal_from_cache
      return unless main_portal
      return unless BaseRedis.key_exists?(Redis::RedisKeys::SET_CURRENT_PORTAL)

      main_portal.make_current
    end
  end

  def url_protocol
    self.ssl_enabled? ? 'https' : 'http'
  end

  # portal specific sso code starts here

  # HashWithIndifferentAccess vs Symbolized Hash
  def sso_options
    @sso_options ||= begin
      val = read_attribute(:sso_options)
      val.is_a?(String) ? JSON.parse(read_attribute(:sso_options)).symbolize_keys! : val&.symbolize_keys!
    end
  end

  def sso_options=(value)
    value = sso_options.merge!(value.symbolize_keys) unless sso_options.nil? or value.blank?
    value = value.to_json if value.present?
    write_attribute(:sso_options, value)
  end
  def set_default_sso_options
    self.sso_options = DEFAULT_SSO_OPTIONS
  end

  def email_id_attr=(value)
    # To be called only from console
    # sso_options has an optional key :email_id_attr whose value specifies the attribute name in the SAML response that contains email address.
    options = self.sso_options.merge!({:email_id_attr => value}) unless self.sso_options.nil?
    update_attribute(:sso_options, options) unless options.nil?
  end

  def email_id_attr
    self.sso_options[:email_id_attr]
  end

  def is_saml_sso?
    self.sso_options[:sso_type].to_i == SsoUtil::SSO_TYPE_BY_KEY[:saml].to_i
  end

  def is_simple_sso?
    self.sso_options[:sso_type].to_i == SsoUtil::SSO_TYPE_BY_KEY[:simple].to_i
  end

  def sso_login_url
    self.sso_options[:login_url]
  end

  def sso_logout_url
    self.sso_options[:logout_url]
  end

  def cert_fingerprint
    self.sso_options[:cert_fingerprint]
  end

  def reset_sso_options
    self.sso_options = nil
  end

  def sanitize_sso_options
    self.sso_options = { login_url: sso_options[:login_url].strip, logout_url: sso_options[:logout_url].strip }
  end

  def popular_articles(user)
    account.solution_articles.from_non_archived_workspaces.visible.from_portal_workspaces.popular(self, user)
  end

  def matches_host?(hostname)
    return if hostname.blank?
    recaptcha_domains = account_domains
    Rails.logger.debug("::::reCAPTCHA response::::: accountId => #{account.id}, domains => #{recaptcha_domains.inspect}, reCAPTCHA hostname => #{hostname}")
    recaptcha_domains.include?(hostname.downcase)
  end

  def clear_support_home_cache
    uri = Rails.application.routes.url_helpers.support_home_path
    key = Digest::SHA2.hexdigest("#{cache_prefix}#{uri}")
    MemcacheKeys.delete_from_cache("views/#{key}")
  end

  def preferences=(value)
    value[:freshid_portal] = preferences['freshid_portal'] if !new_record? && freshid_phase3_check?
    super(value)
  end

  def default_sso_url
    preferences.dig('sso_redirect', 'uri')
  end

  def default_sso
    preferences&.dig('sso_redirect')
  end

  def enable_portal_designer_on_create!
    return if portal_designer_key_set?
    enable_portal_designer! # enable feature first then create version, to avoid infinite loops.
    create_portal_version
  end

  def enable_portal_designer!
    unset_portal_designer
    BaseRedis.set_key(portal_designer_key, true)
  end

  def disable_portal_designer!
    unset_portal_designer
    BaseRedis.remove_key(portal_designer_key)
  end

  def allow_portal_designer?
    return @allow_portal_designer if defined?(@allow_portal_designer)
    @allow_portal_designer = try_it_out? || portal_designer?
  end

  def allow_portal_designer_preview?
    return @allow_portal_designer_preview if defined?(@allow_portal_designer_preview)
    @allow_portal_designer_preview = (try_it_out? && preview?) || portal_designer?
  end

  def portal_designer?
    return @portal_designer if defined?(@portal_designer)
    @portal_designer = account.portal_designer? && portal_designer_key_set? && account.features_included?(:layout_customization)
  end

  def fetch_full_url(protocol = nil, port = nil)
    protocol ||= ssl_enabled? ? 'https://' : 'http://'
    portal_url = protocol + host + port.to_s
    portal_url
  end

  def workspace_ids=(ids)
    self.workspaces = ids
  end

  def workspaces=(ids)
    backup_workspace_ids
    update_workspaces(ids || [])
    if persisted? && !changed? && (@old_workspace_ids || []).sort != workspaces.pluck(:display_id).sort
      update(updated_at: Time.current)
    end
  end

  def add_workspace(workspace_id)
    self.workspaces = workspaces.pluck(:display_id) | [workspace_id]
  end

  def dedicated_client?
    workspaces.size == 1
  end

  def configs
    (self[:configs]|| {}).with_indifferent_access
  end

  def configs=(new_configs)
    super(configs.deep_merge(preprocess_configs new_configs))
  end

  def va_testing_config
    (configs[:virtual_agent] || {}).with_indifferent_access
  end

  def va_testing_config=(config)
    self[:configs] = (configs || {}).deep_merge({virtual_agent: config})
  end

  def preprocess_configs(new_configs)
    new_configs.each_with_object({}.with_indifferent_access) do |(key, value), result|
      result[key] = PORTAL_CONFIG_FEATURES.include?(key.to_sym) ? ActiveModel::Type::Boolean.new.cast(value) : value
    end
  end

  def change_request_group_ids
    configs.key?(:change_request_group_ids) ? configs[:change_request_group_ids] : nil
  end

  def config_enabled?(config)
    return Account.current.features_included?(config) if !Account.current.mee_multiple_portals_erm? || !PORTAL_CONFIG_FEATURES.include?(config)
    configs.key?(config) ? configs[config] : Account.current.features_included?(config)
  end
  
  def update_freshid_check?
    saved_change_to_name? || saved_change_to_portal_url? || saved_change_to_ssl_enabled? || unmap_product_workspace_ids.present? || map_product_workspace_ids.present? || login_config_changed_recently?
  end

  def add_msp_client_mapping
    return unless account.features_included?(:multiple_portals)

    @skip_logout_out = true
    add_workspace(Client::MSP_CLIENT_DISPLAY_ID)
  end

  def va_enabled?
    if Account.current.chat_ai_agent_studio_enabled?
      return chat_ai_agent_access_valid?
    end

    return Account.current.virtual_agent_portal_enabled? unless Account.current.mee_va_controlled_rollout?
    Account.current.virtual_agent_portal_enabled? && va_access_valid?
  end

  def ai_agent_studio_enabled_portal?
    account.chat_ai_agent_studio_enabled? && chat_ai_agent_access_valid?
  end

  def remove_existing_shared_settings(workspace_ids)
    WorkspaceSharedSetting.where(
      workspace_id: workspace_ids,
      setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]
    ).delete_all
  end

  def default_client_present?
    workspaces.exists?(display_id:Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end
  alias_method :global_workspace_mapped?, :default_client_present?

  # NOTE: If all workspaces are mapped, this will return global workspace display id alone.
  def workspace_display_ids
    @_workspace_display_ids ||= workspaces.pluck(:display_id)
  end

  def all_workspaces_mapped?
    workspace_display_ids.include?(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  def primary_workspace_mapped?
    all_workspaces_mapped? || workspace_display_ids.include?(::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
  end

  # Display IDs from this portal's workspace mapping. If global workspace is mapped, returns every
  # workspace display_id for the current account (Workspace is account-scoped via default_scope).
  def portal_scoped_workspace_display_ids
    return Account.current.all_ws_from_cache_by_display_id.keys if all_workspaces_mapped?

    workspace_display_ids
  end

  def self.current_or_main
    Portal.current || Account.current.main_portal_from_cache
  end

  def self.secondary_portal_exists?
    exclude_main_portal.exists?
  end

  def accessible_portal_solution_categories
    return PortalSolutionCategory.all if ::Account.current.multiple_portals_itsm_enabled?
    portal_solution_categories
  end

  def get_client_ids_from_display_ids(display_ids)
    return [] if display_ids.blank?
    workspaces = account.workspaces_from_cache_by_display_ids

    ids = workspaces.select { |display_id, _workspace| display_ids.include?(display_id) }
                .values
                .pluck(:id) # Fetch IDs of matching display_ids

    Rails.logger.info("Matching Workspace IDs: #{ids.inspect}") # Log the matching IDs
    ids
  end

  private

    def capture_central_snapshot
      @_central_changes_snapshot ||= Portal::CentralChangesSnapshot.new(self)
    end

    def collect_model_changes
      super
      if workspace_changed?
        @central_changes = workspace_mapping_changes
      else 
        @central_changes
        .merge!(capture_central_snapshot.changes)
        .except!(*CENTRAL_MODEL_CHANGES_EXCLUDED_KEYS)
      end
    end

    def workspace_changed?
      old_ids = (@old_workspace_ids || []).sort
      new_ids = workspaces.pluck(:display_id).sort
      old_ids != new_ids
    end

    def workspace_mapping_changes
      { workspace_display_ids: [@old_workspace_ids, workspaces.pluck(:display_id).sort] }
    end

  def enqueue_folder_portal_access_unmap_worker
    return unless Account.current.esm_multiple_portals_itsm?
    Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3! if @preserved_folder_before_destroy.size > SIDEKIQ_PAYLOAD_FOLDER_ID_LIMIT
    SidekiqWorker.enqueue(Solution::Folder::UnmapPortalWorker, { folder_ids: @preserved_folder_before_destroy })
  end

    def logout_user_sessions
      if @skip_logout_out
        Rails.logger.info "Skipping logout user sessions for portal mapping update" 
        return
      end

      combined_workspace_ids = (map_product_workspace_ids.to_a + unmap_product_workspace_ids.to_a).uniq
      SidekiqWorker.enqueue(LogoutUsersWorker, { workspace_ids: combined_workspace_ids, event_type: Client::EVENT_TYPE[:portal_mapping_updated] })
    end
    def portal_designer_key_set?
      BaseRedis.get_key(portal_designer_key)
    end

    def unset_portal_designer
      remove_instance_variable(:@allow_portal_designer) if defined?(@allow_portal_designer)
      remove_instance_variable(:@allow_portal_designer_preview) if defined?(@allow_portal_designer_preview)
      remove_instance_variable(:@portal_designer) if defined?(@portal_designer)
    end

    def portal_preview_key
      Redis::RedisKeys::IS_PREVIEW % { account_id: account_id, user_id: User.current.id, portal_id: id }
    end

    def preview_url_key
      Redis::RedisKeys::PREVIEW_URL % { account_id: account_id, user_id: User.current.id, portal_id: id }
    end

    def portal_designer_key
      Redis::RedisKeys::PORTAL_DESIGNER_FEATURE % { account_id: account_id, portal_id: id }
    end

    def try_it_out_key
      Redis::RedisKeys::PORTAL_DESIGNER_TRY_IT_OUT % { account_id: account_id, portal_id: id }
    end

    def valid_sso_options?
      if self.sso_enabled?
        self.errors.add(:sso_options, I18n.t('admin.security.index.login_url_error_info')) if self.sso_options[:login_url].blank?
        if self.is_saml_sso? && self.sso_options[:cert_fingerprint].blank?
          self.errors.add(:sso_options, I18n.t('admin.security.index.cert_fingerprint_error_info'))
        end
      end
    end

    def generate_secret_token
      domain = self.main_portal? ? self.account.full_domain : self.portal_url
      self.shared_secret = Digest::SHA256.hexdigest(Helpdesk::SHARED_SECRET + domain + Time.now.to_f.to_s).downcase
    end

    def update_users_language
      # portal cache is cleared on after_commit but model callback is invoked before observer callback
      # hence account.language has previously updated language, hence forcing to fetch directly for db bypassing cache
      # https://github.com/rails/rails-observers
      account.all_users.update_all(language: account.main_portal.language) unless account.features_included?(:multi_language)
    end

    def main_portal_language_changes?
      main_portal and @portal_changes.key?(:language)
    end

    def delete_module_names_file
      return unless CustomTranslate.enabled?
      CustomTranslate.destroy_for(@portal_changes[:language][0])
      CustomTranslate.clear_cache(@portal_changes[:language][0])
      CustomTranslate.disable! unless account.itil_attachments.custom_translations.exists?
    end

    def backup_portal_changes
      @portal_changes = changes_to_save
    end

    def handle_icon(icon_field, icon_attr)
      unless send(icon_field)
        icon = send("build_#{icon_field}")
        icon.description = icon_field
        icon.content = icon_attr[:content]
        icon.account_id = account_id
        icon.save
      else
        send(icon_field).update(icon_attr)
      end
    end

    def format_portal_url
      self.portal_url = portal_url.present? ? Fcm::ApiWrapper.format_custom_domain(portal_url) : nil
    end

    def validate_preferences
      preferences.each do |key, value|
        if ["header_color", "tab_color", "bg_color"].include?(key)
          errors.add(:base, "Please enter a valid hex color value.") unless value =~ HEX_COLOR_REGEX
        elsif key == 'contact_info'
          preferences[key] = RailsFullSanitizer.sanitize(value)
        elsif key == 'logo_link'
          preferences[key] = RailsFullSanitizer.sanitize(value)
          errors.add(:base, "Please enter a valid linkback url.") unless (value.blank? || value =~ ApiConstants::URL_REGEX)
        elsif key == 'apply_dew_color'
          preferences[key] = value.to_s.to_bool
        end
      end
    end

    def cache_version
      key = Redis::RedisKeys.key(:portal_cache_version, self.account_id)
      get_portal_redis_key(key) || 0
    end

    # * * * POD Operation Methods Begin * * *
    def handle_domain_mapping_update(old_domain, abort_on_error:)
      action = (transaction_include_any_action?([:create]) && new_record?) ? :create : :update
      request_parameters = {
        target_method: :update_domain_mapping_for_pod,
        operation: action,
        old_domain: old_domain,
        custom_portal: {
          portal_id: id,
          account_id: account_id,
          domain: portal_url
        }
      }

      if AccountSignup::SignupHelper.local_signup_enabled?
        GlobalSidekiqWorker.enqueue(PodShardMappingUpdate, request_parameters)
        return
      end

      begin
        response = Fdadmin::ApiCalls.connect_main_pod(request_parameters)
        raise ActiveRecord::Rollback unless response["account_id"]
      rescue Exception => e
        NewRelic::Agent.notice_error(e, { custom_params: { description: e.message }})
        errors.add(:base, "Portal url has already been taken")
        abort_on_error ? throw(:abort) : false
      end
    end

    def update_custom_portal
      return unless Fdadmin::ApiCalls.non_global_pods? && portal_url_changed? && !(portal_url.blank? && portal_url_was.blank?)
      handle_domain_mapping_update(portal_url_was, abort_on_error: true)
    end

    def after_update_custom_portal
      return unless Fdadmin::ApiCalls.non_global_pods? && saved_change_to_portal_url? && !(portal_url.blank? && portal_url_before_last_save.blank?)
      handle_domain_mapping_update(portal_url_before_last_save, abort_on_error: false)
    end
  # * * * POD Operation Methods End * * *

    def account_domains
      valid_domains = [account.full_domain]
      valid_domains << portal_url if portal_url.present?
      valid_domains
    end

    def handle_freshid?
      account.freshid_key_exists? && !account.freshid_migration_in_progress? && !account.multi_account_msp_enabled? && (self.previous_changes.key?('sso_enabled') || (destroyed? && !destroyed_by_association))
    end

    def process_freshid_migration
      if !account.freshid_enabled? && sso_disabled? && !account.portals.where(sso_enabled: true).exists?
        SidekiqWorker.enqueue(Freshid::AgentsMigration, {})
      elsif account.freshid_enabled? && sso_enabled?
        SidekiqWorker.enqueue(Freshid::AgentsMigration, { revert_migration: true })
      end
    end

    def sso_disabled?
      destroyed? ? sso_enabled : !sso_enabled
    end

  def create_template
    build_template.account_id = account_id
    template.save
  end

  def backup_changes
    @old_object = Portal.find_by(account_id: account_id, id: id)
    @all_changes = changes
    @preserved_folder_before_destroy = solution_folders.ids
  end

  def create_shard_mapping
    return if portal_url.blank?
    create_domain_mapping
  end

  def update_shard_mapping
    if portal_url.blank?
      remove_domain_mapping
    elsif  @old_object.portal_url.blank? and !portal_url.blank?
      create_domain_mapping
    else
      domain_mapping = DomainMapping.find_by(portal_id: id, account_id: account_id)
      domain_mapping.update_attribute(:domain, portal_url)
    end
  end

  def create_domain_mapping
    shard_mapping = ShardMapping.find_by(account_id: account_id)
    shard_mapping.domains.create!({domain: portal_url, account_id: account_id, portal_id: id})
  end

  def remove_domain_mapping
    domain_mapping = DomainMapping.find_by(portal_id: id, account_id: account_id)
    domain_mapping.destroy if domain_mapping
  end

  def remove_custom_domain_from_global
    request_parameters = {
      target_method: :remove_domain_mapping_for_pod,
      domain: portal_url,
      account_id: account_id
    }
    begin
      response = Fdadmin::ApiCalls.connect_main_pod(request_parameters)
      raise ActiveRecord::Rollback unless response['account_id']
    rescue Exception => e
      NewRelic::Agent.notice_error(e, {custom_params: {description: e.message}})
      return false
    end
  end

  def update_freshid?
    account.freshid_integration_enabled? && main_portal && previous_changes.key?('portal_url')
  end

  def update_workato?
    previous_changes.key?('portal_url') && account.features_included?(:connector_apps)
  end

  def update_cname_to_freshid
    account_params = { domain: account.full_domain, name: account.name, url: (portal_url.present? ? "https://#{portal_url}/support/login" : nil) }
    if account.freshid_org_v2_enabled?
      v2_params = { freshid_v2: true, organisation_domain: account.organisation_domain, domain: account_params[:domain] }
      v2_params[:freshid_account_params] = account_params.symbolize_keys!
      account_params = v2_params
    end
    SidekiqWorker.enqueue(Freshid::AccountDetailsUpdate, account_params)
  end

  def update_cname_to_workato
    client = Workato::Client.new
    client.enqueue_tenant_update(frame_origin: full_url)
  end

  def update_cname_to_freshrelease
    dispatch_url_change(:domain_changed, :cname_changed, portal_url, @old_object.portal_url)
  end

  def portal_url_changes?
    @all_changes&.key?(:portal_url)
  end

  def validate_portal_url_format?
    return false if account.multiple_portals_itsm_enabled?
    true
  end

  def validate_cert_request_needed?
    return false if Rails.env.staging? && account.skip_portal_cname_chk?
    # Skip cert validation on create; Portal::MultiplePortalValidator#validate_auto_generated_portal_url already rejects portal_url ending with base domain.
    return false if account.multiple_portals_itsm_enabled? && new_record?
    portal_url_changed?
  end

  def cert_request_needed?
    return false if Rails.env.staging? && Account.current&.skip_portal_cname_chk?
    saved_change_to_portal_url?
  end

  def create_cert
    self.ssl_enabled = false
    return if portal_url.blank?
    fcm_response = Fcm::ApiWrapper.get_instance.get_certificate(portal_url)
    if Fcm::ApiWrapper.success?(fcm_response)
      errors.add(:portal_url, I18n.t(:'account.custom_ssl.error.cert_create_error')) and return if Fcm::ApiWrapper.delete_in_progress?(fcm_response)
      return if Fcm::ApiWrapper.certificate?(fcm_response)
    end
    result = Fcm::ApiWrapper.get_instance.create_certificate(portal_url)
    errors.add(I18n.t('account.custom_ssl.error.lable'), result[:err_msg]) unless result[:status]
  end

  def enqueue_ssl_status_poller
    return unless portal_url
    Fcm::ApiWrapper.enqueue_status_poller(id)
  end

  def delete_cert
    return if Rails.env.staging? && Account.current.skip_portal_cname_chk?
    return if @old_object.portal_url.end_with?(".#{Helpdesk::HOST[Rails.env.to_sym]}") && Account.current.multiple_portals_itsm_enabled?
    delet_cert_url = @old_object.portal_url
    SidekiqWorker.enqueue(FcmWorker, { method: :delete, portal_url: delet_cert_url }) if delet_cert_url.present?
  end

  def add_default_workspace_mapping
    WorkspaceStrategies::Helpers::Portal.fetch(:add_default_ws_mapping, portal: self, account_mode: account.mode)
  end

  def add_default_login_config
    WorkspaceStrategies::Helpers::Portal.fetch(:add_default_login_config, portal: self, account_mode: account.mode)
  end

  def update_workspaces(new_workspace_ids)
    new_workspace_ids = new_workspace_ids.map(&:to_i)
    to_insert = account.workspaces.where(display_id: new_workspace_ids).pluck(:display_id)
    to_delete = workspaces.pluck(:display_id) - new_workspace_ids
    workspace_shared_settings.where(workspace_id: to_delete).delete_all
    self.unmap_product_workspace_ids = get_client_ids_from_display_ids(to_delete)
    to_insert = to_insert - workspaces.pluck(:display_id)
    # MSP: One workspace can only map to ONE portal (remove ALL mappings from other portals)
    WorkspaceStrategies::Helpers::Portal.fetch(:cleanup_existing_workspace_mappings, self, to_insert, to_delete)
    to_insert.each do |workspace_id|
      workspace_shared_settings.build(
        workspace_id: workspace_id,
        created_by: User.current.id
      ).save!
    end
    self.map_product_workspace_ids= get_client_ids_from_display_ids(to_insert)
    Rails.logger.info("Unmapped Product Workspace IDs: #{self.unmap_product_workspace_ids}")
    Rails.logger.info("Mapped Product Workspace IDs: #{self.map_product_workspace_ids}")
    WorkspaceStrategies::Helpers::Portal.fetch('update_workspace_mapping_in_fid', self, account_mode: account.mode)
  end

  def update_cname_to_service_bot_consumers
    return unless Account.current.installed_app_data(:service_bot_slack)
    SidekiqWorker.enqueue(ServiceBot::PublishToConsumers, consumers: %w(freshconnect freshchannel), channel_type: :slack)
  end

  def main_portal_url_changed?
    main_portal? && (previous_changes['portal_url'] || previous_changes['main_portal'])
  end

  def main_portal_name_changed?
    main_portal? && previous_changes['name'].present?
  end

  def update_portal_details_in_oncall
    Ocs::Worker::UpdateAccount.enqueue
  end

  def create_portal_version
    Portal::Version.reset_all_to_default(self)
  end

  def update_citadel_portal_domains
    SidekiqWorker.enqueue(UpdateCitadel, {
      action: :update_account, 
      extra_domains_action: 'portal_url_update'
    })
  end

  def testing_config_service
    @testing_config_service ||= ServiceBot::Services::TestingConfigService.new(
      params: {channel_type: 'support_portal', workspace_id: nil}
    )
  end

  def va_access_valid?
    va_launched_for_all? || (testing_config_service.user_in_testing_group?(User.current&.id) && va_testing_config[:enabled])
  end

  def va_launched_for_all?
    configs.blank? || va_testing_config.blank? || (!va_testing_config[:testing_mode] && va_testing_config[:enabled])
  end

  def push_to_central_v2?
    Account.current&.esm_multiple_portals_itsm?
  end

  def push_to_central_v2(params = collect_properties_v2)
   if params[:central_operation].to_s == 'update' && params[:central_changes][:model_changes].blank?
      reset_central_tracking_state!
      return
    end
    super
    reset_central_tracking_state!
  end

  def reset_central_tracking_state!
    @central_changes = nil
    @old_workspace_ids = nil
    remove_instance_variable(:@_central_changes_snapshot) if defined?(@_central_changes_snapshot)
  end

  def backup_workspace_ids
    return if @old_workspace_ids
    @old_workspace_ids = persisted? ? workspaces.pluck(:display_id) : []
  end

  def chat_ai_agent_access_valid?
    mapping = active_portal_ai_agent_mapping

    return false unless mapping

    ai_agent_mapping_accessible_to_current_user?(mapping)
  end

  def active_portal_ai_agent_mapping
    account.ai_agent_channel_mappings
          .by_channel(:support_portal)
          .by_channel_instance(id.to_s)
          .active
          .joins(:ai_agent)
          .merge(AiAgent.active)
          .first
  end

  def ai_agent_mapping_accessible_to_current_user?(mapping)
    ai_agent_deployed_for_all?(mapping) || ai_agent_user_in_testing_group?(mapping)
  end

  def ai_agent_deployed_for_all?(mapping)
    !mapping.testing_mode
  end

  def ai_agent_user_in_testing_group?(mapping)
    return false unless mapping.testing_mode

    current_id = User.current&.id
    return false unless current_id

    group = mapping.testing_group
    return false unless group.is_a?(Hash)

    user_ids = Array.wrap(group.with_indifferent_access[:users]).map(&:to_i)
    user_ids.include?(current_id.to_i)
  end
end
