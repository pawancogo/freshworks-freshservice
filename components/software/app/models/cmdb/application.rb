class Cmdb::Application < ApplicationRecord

	self.table_name = "cmdb_applications"
	self.primary_key = :id
  FLEXIFIELD_CLASSES = ['Cmdb::ApplicationFieldData', 'Cmdb::ApplicationTextFieldData'].freeze

  include Search::V2::Utils
	include Cmdb::ApplicationClassification
  include Software::SamHelper
  include ::UtilityConcerns::CentralService
  include Enrichment::Constant
  include Contract::ContractConstants
  include Marketplace::ApiHelper
  include Workspace::NonArchivedScope
  include Search::Association::Index
  include ::SearchConcerns::Esv2CentralSync

  STATUS_CODES = {
    1 => :restricted,
    2 => :ignored,
    3 => :managed,
    4 => :discovered,
    5 => :disabled,
    6 => :in_review
  }.freeze

  STATUS_KEYS_BY_LABELS = STATUS_CODES.invert

  APP_TYPES = {
    1 => :desktop,
    2 => :saas,
    3 => :mobile
  }.freeze

  GRAPH_TYPES = {
    1 => :line,
    2 => :bar,
    3 => :pie
  }.freeze

  AUTHOR_TYPE = {
    asset_discovery: 1,
    user: 2,
    slack: 3,
    'microsoft 365': 4,
    dropbox: 5,
    zoom: 6,
    okta: 7,
    azuread: 8,
    gsuite: 9,
    device42: 10
  }.freeze

  # Added Software::ApplicationConstants::APP_TYPE_IN_ORDER having APP_TYPE as reference. This constant needs to be modified when APP_TYPE is modified.

  ES_ATTRIBUTES = [:workspace_id, :name, :status_id, :manufacturer_id, :category_id, :account_id, :created_at, :updated_at].freeze

  TEXT_ATTRIBUTES = [:description, :notes, :overview, :graph_data, :last_sync_date, :saas_discovered]

  concerned_with :central_v2_methods
  include ::Cmdb::Application::CentralV2Methods

  serialize :additional_data, HashWithIndifferentAccess
	xss_sanitize  only: [:name], plain_sanitizer: [:name]
  attr_accessor :source_list, :category_name, :manufacturer_name, :old_source_list, :from_discovery, :correlation_id, :transaction_id, :trace_id, :is_hagrid_enabled, :skip_mandatory_field_check

  delegate :name, :email, :avatar_url, to: :manager, prefix: :manager, allow_nil: true
  delegate :active_fields, to: :custom_form, allow_nil: true
  alias_attribute :status, :status_id
  alias_attribute :publisher_id, :manufacturer_id
  alias_attribute :user_count, :users_count
  alias_attribute :installation_count, :installations_count

  before_destroy :check_for_associations

	belongs_to_account
	belongs_to :manufacturer, class_name: "Itil::Vendor"
	belongs_to :application_category, class_name: "Cmdb::ApplicationCategory", foreign_key: :category_id
  belongs_to :manager, class_name: "User", foreign_key: :user_id
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :cmdb_applications

  has_fields flexifield_classes: FLEXIFIELD_CLASSES, form_id: 'application_form_id'

	has_many :application_installations, class_name: "Cmdb::ApplicationInstallation", dependent: :delete_all
	has_many :installed_machines, class_name: "Cmdb::ConfigItem", through: :application_installations, source: :config_item
  has_many :licenses, class_name: "Cmdb::Contract"

  has_many :application_users, class_name: "Cmdb::ApplicationUser", dependent: :destroy
  has_many :users, through: :application_users

  has_many :source_mappings, -> { where(item_type: Cmdb::SourceMapping::ITEM_TYPES[:application])}, class_name: "Cmdb::SourceMapping", dependent: :destroy, foreign_key: :item_id
  has_many :sources, through: :source_mappings, source: :application_source

  has_many :catalog_items, -> { where(item_type: Catalog::ItemConstants::ITEM_TYPE[:software]) }, class_name: "Catalog::Item", dependent: :nullify, foreign_key: :product_id
  has_many :spends, -> { where(item_type: Cmdb::Expense::ITEM_TYPES[:cmdb_application]) }, class_name: "Cmdb::Expense", dependent: :delete_all, foreign_key: :item_id
  has_many :application_requests, -> { where(item_type: Cmdb::Request::ITEM_TYPE[:cmdb_application]) }, class_name: "Cmdb::ApplicationRequest", foreign_key: :item_id, dependent: :destroy

  has_many :application_insights, class_name: "Cmdb::ApplicationInsight", dependent: :destroy

  has_many :ci_relationships, as: :primary, class_name: 'Cmdb::CiRelationship', dependent: :destroy, inverse_of: :primary
  has_many :reverse_ci_relationships, as: :secondary, class_name: 'Cmdb::CiRelationship', dependent: :destroy, inverse_of: :secondary

  before_validation :set_category, :set_manufacturer, :set_workspace
  before_validation :set_app_status, if: -> { status_id.nil? }

	validates_presence_of :name
  validates_uniqueness_of :name, message: :'has already been taken', scope: :account_id, case_sensitive: false, if: :name_changed?
  validate :saas_ignore_status_restriction, on: [:update]

  handle_record_not_unique({index: 'index_cmdb_applications_on_accid_name_instid_confid_authortype', message: { name: :taken }}, {index: 'index_cmdb_applications_on_account_id_and_device42_id', message: { device42_id: :taken }} )

  before_save :set_alias_name, unless: Proc.new { saas_discovered.present? }
  before_save :update_catalog_items, if: :status_id_changed?

  after_save :manipulate_application_source
  after_update :update_po_managed_app_items
  after_destroy :update_purchase_order_items

  after_commit ->(obj) { obj.send_to_esv2 }, on: :create
  after_commit ->(obj) { obj.send_to_esv2_worker("destroy") }, on: :destroy
  after_commit :update_es_doc, on: :update

  central_publishable central_target: :cmdb_application, blueprint: Software::ApplicationBlueprint

  default_scope { where(deleted: false) }

  scope :permissible, lambda { |user|
    query = Workspace::PermissibleQuery::CmdbApplications.build(user)
    where(query)
  }

  TEXT_ATTRIBUTES.each do |attr|
    define_method("#{attr}") do
      additional_data["#{attr}"]
    end

    next if [:overview, :graph_data, :last_sync_date, :saas_discovered].include?(attr)
    define_method("#{attr}=") do |value|
      self[:additional_data]["#{attr}"] = RailsFullSanitizer.sanitize(value)
    end
  end

  def to_s
    name
  end

  def overview=(attrs)
    return unless attrs.is_a?(Array)
    attrs.each do |hs|
      next unless hs.is_a?(Hash)
      hs[:key] = RailsFullSanitizer.sanitize(hs[:key])
      hs[:value] = RailsFullSanitizer.sanitize(hs[:value])
    end
    # TODO_CLEANUP_RAILS5
    attrs = attrs.to_unsafe_h.with_indifferent_access if attrs.respond_to?(:to_unsafe_h)
    self[:additional_data][:overview] = attrs
  end

  def graph_data=(attrs)
    return unless attrs.is_a?(Array)
    attrs.each do |hs|
      next unless hs.is_a?(Hash)
      hs[:name] = RailsFullSanitizer.sanitize(hs[:name])
      hs[:description] = RailsFullSanitizer.sanitize(hs[:description])
      hs[:metric] = RailsFullSanitizer.sanitize(hs[:metric])
    end
    # TODO_CLEANUP_RAILS5
    attrs = attrs.to_unsafe_h.with_indifferent_access if attrs.respond_to?(:to_unsafe_h)
    self[:additional_data][:graph_data] = attrs
  end

  def last_sync_date=(date)
    self[:additional_data][:last_sync_date] = date
  end

  def saas_discovered=(val)
    self[:additional_data][:saas_discovered] = val
  end

  def set_flexifield_form_id
    flexifield.form_id = @custom_form.id
  end

  def custom_form
    @custom_form ||= account.cmdb_application_form
  end

  def custom_field_aliases
    @custom_field_aliases ||= begin
      custom_form.custom_fields.map(&:name)
    end
  end

  def custom_fields
    custom_field.each_with_object({}) { |(k, v), hash| hash[(k.starts_with?('cf_') ? k[3..-1] : k)] = v }
  end

  	class << self

  	  def find_or_create_app_category cat_name
        return nil if cat_name.blank?
        sanitized_category_name = Cmdb::ApplicationCategory.sanitize_value(cat_name)
        (app_category = Cmdb::ApplicationCategory.find_by(name: sanitized_category_name)) && (return app_category)
  	    Cmdb::ApplicationCategory.create({name: cat_name.strip})
  	  end
  	end

    def to_esv2_json
      as_json(
        root: false,
        tailored_json: true,
        methods: [ :manufacturer_name, :category_name],
        only: ES_ATTRIBUTES,
      ).to_json
    end

    def manufacturer_name
      manufacturer.try(:name)
    end

    def category_name
      application_category.try(:name)
    end

    def workspace_name
      workspace.try(:name)
    end

    def update_es_doc
      # installation_count is not captured in ES
      send_to_esv2 if previous_changes.slice(*ES_ATTRIBUTES).size > 1
    end

    def check_for_associations(from_controller = false)
      return unless licenses.exists?
      errors.add(:base, I18n.t("cmdb.applications.errors.delete_contract_error"))
      return false if from_controller
      throw(:abort)
    end

    def source_names
      self.sources.map(&:name)
    end

    def source_id
      sources&.first&.choice_id
    end

    def source_value
      sources&.first&.value
    end

    def update_catalog_items
      return if managed? || catalog_items.empty?
      catalog_items.update_all(product_id: nil)
    end

    def set_category
      unless @category_name.nil?
        # .present? to check if category has to be nullified or not.
        if @category_name.present?
          self.category_id = Cmdb::ApplicationCategory.find_or_create_by!(name: Cmdb::ApplicationCategory.sanitize_value(@category_name)).id
        else
          self.category_id = nil
        end
      end
    end

    def set_manufacturer
      return unless @manufacturer_name.present?
      manufacturer = Itil::Vendor.find_or_initialize_by(name: @manufacturer_name)
      if manufacturer.new_record?
        manufacturer.vendor_type = 1
        Rails.logger.error "Error in creating publisher for application: #{manufacturer.errors.full_messages}" unless manufacturer.save(validate: false)
      end
      self.manufacturer_id = manufacturer.id
    end

  def create_or_update_sources
    if source_list.is_a? Array
      Rails.logger.info("Account Id [#{Account.current.id}] Application Id [#{id}] CMDB application sources #{source_list}") if source_list.length > 1
      [Cmdb::ApplicationSource.find_or_create_by(value: source_list.first)]
    else
      [Cmdb::ApplicationSource.find_or_create_by(value: source_list)]
    end
  end

  def manipulate_application_source
    # if source_list is nil do nothing
    return if source_list.nil?
    if source_list.present?
      new_sources = create_or_update_sources
    else
      new_sources = []
    end
    self.old_source_list = source_names
    self.sources = new_sources
  end

    def managed?
      self.status_id == STATUS_CODES.key(:managed)
    end

    def saas?
      application_type == APP_TYPES.key(:saas)
    end

  def contracts_count
    licenses.size
  end

  def potential_saving_cost
    low_usage_users_count = application_users.where(Cmdb::ApplicationInsight.low_usage_condition(minimum_usage_threshold)).count
    return if low_usage_users_count == 0
    apps_util_info = Cmdb::ApplicationInsight.apps_utilization([id])
    Cmdb::ApplicationInsight.app_cost_savings(apps_util_info, id, low_usage_users_count)
  end

  def flexifield_data
    flexifield_0
  end

  def flexifield_text
    flexifield_1
  end

  def type_name
    APP_TYPES[application_type].to_s.humanize
  end
  alias_method :application_type_name, :type_name

  def status_name
    (STATUS_CODES[status_id] || STATUS_CODES[4])&.to_s&.humanize  # the default status should be discovered.
  end

  def get_manager_info
    return nil unless user_id
    {
      name: manager.try(:deactivated_name)
    }
  end

  def get_manager_data
    manager_hash = get_manager_info
    manager_hash.merge({
      avatar_url: manager_avatar_url,
      id: user_id,
      value: manager_name,
      email: manager_email
    }) if manager_hash
  end

  def integration_name
    app_name = get_integration_name
    return '' unless app_name.present?
    app_name
	end

	def get_integration_name
		begin
			directory_name = Directory::Software.find_by(id: directory_ref_id)&.name
			app_exists = Software::ApplicationConstants::MKP_DIRECT_INTEGRATION_APP_NAMES.with_indifferent_access.key? directory_name
			return unless app_exists
      mkp_app_name(directory_name)
		rescue => e
			Rails.logger.info "Error occurred while fetching mkp apps for account #{Account.current.id} - #{e}" && return
		end
	end

  def mkp_app_name(directory_name)
    app_list = installed_mkp_apps(:integrations_list)
    app_installed = app_list[:installed_mkp_apps].detect(-> { false }) do |app|
      check_app_installation_and_saas_discovery(app, directory_name)
    end
    return Software::ApplicationConstants::MKP_DIRECT_INTEGRATION_APP_NAMES[directory_name.to_sym] unless app_installed
  end

  def check_app_installation_and_saas_discovery(app, directory_name)
    installed = app[:extension_details]["display_name"]&.downcase.include?(directory_name.downcase)
    return unless installed
    saas_enabled = app[:installation_details]['configs']&.[]('storeData')&.any? { |data| data['saas_enabled'] == true }
    installed && saas_enabled
  end

  def get_last_discovery_date(method)
    method.eql?('users') ? last_users_discovery_date : last_installations_discovery_date
  end

  Software::ApplicationConstants::UPDATE_USAGE.each do |method|
    define_method :"update_#{method}_usage" do
      begin
        "Software::#{method.capitalize}UsageDataBitsDiscarder".constantize.new(self).call
        true
      rescue => e
        Rails.logger.error("Updating application #{method} usage data failed. Error:#{e.message}, app_id:#{id}, account_id:#{account_id} - #{e.backtrace.join("\n")}")
        false
      end
    end
  end

  def summary
    summary_result = {}
    summary_result[:usage_overview] = login_based_usage_info if saas?
    summary_result.merge!({
      utilization_overview: utilization_info,
      license_overview: license_overview }) if account.features_included?(:contract) && managed?
    summary_result
  end

  def users_count_based_on_usage(mask_constant = Software::ApplicationConstants::USAGE_MASK_CONSTANT)
    select_query = 'SELECT
                      sum(case when usage_percentage >= ? then 1 else 0 end) AS active_usage_count,
                      sum(case when usage_percentage < ? and usage_percentage != 0 then 1 else 0 end) AS low_usage_count,
                      sum(case when usage_percentage = 0 then 1 else 0 end) AS zero_usage_count
                    FROM (
                      SELECT
                        @usage_days := (
                          case
                            when (DATEDIFF(CURDATE(), first_used) + 1 > 60)
                            then 60
                            else DATEDIFF(CURDATE(), first_used) + 1
                          end
                        ) AS usage_days,
                      FLOOR(
                        BIT_COUNT((usage_data & ?) & ((1 << @usage_days) - 1)) / @usage_days
                         *
                        100
                      ) AS usage_percentage
                      FROM
                        cmdb_application_users
                      WHERE
                        first_used is not null AND
                        last_used is not null AND
                        account_id = ? AND
                        application_id = ?
                    ) AS temp;'
    result = ActiveRecord::Base.execute(select_query, minimum_usage_threshold, minimum_usage_threshold, mask_constant, account_id, id).first
    result.compact.present? ? { active_usage: result[0], low_usage: result[1], no_usage: result[2] } : { active_usage: 0, low_usage: 0, no_usage: 0 }
  end

  def login_based_usage_info
    data = users_count_based_on_usage
    {
      active: data[:active_usage],
      low_usage: data[:low_usage],
      no_usage: data[:no_usage],
      no_usage_data: user_count - (data[:active_usage] + data[:low_usage] + data[:no_usage])
    }
  end

  def utilization_info
    @active_contract_ids = licenses.exclude_archived_ws.active.select(:id).map(&:id)
    @license_info = licenses.exclude_archived_ws.active
                    .joins('INNER JOIN cmdb_contract_renewal_items line_item ON (cmdb_contract_renewals.account_id = line_item.account_id AND cmdb_contract_renewals.id = line_item.renewal_id )')
                    .where('line_item.allocation_type = ?', ALLOCATION_TYPE.key(:limit_users))
                    .select(' SUM(line_item.item_count) AS licenses_purchased,
                              SUM(cmdb_contract_renewals.cost) AS amount_spent,
                              SUM(CASE WHEN line_item.item_count IS NULL THEN 1 END) AS unlimited_license').first
        {
          licenses_purchased: @license_info.unlimited_license ? 'unlimited' : (@license_info.licenses_purchased || 0),
          user_count: user_count,
          installation_count: installation_count
        }
  end

  def license_overview
    result = ActiveRecord::Base.execute('SELECT
            CASE
              WHEN history_type = ? THEN min_end_date
              WHEN renewal_type = ? THEN min_start_date
              WHEN renewal_type = ? THEN max_end_date
            END as upcoming_date,
            CASE WHEN history_type = ? AND renewal_type = 1 THEN true END as renewal
            FROM (select
              MAX(history_type) as history_type, MAX(renewal_type) as renewal_type,
              MIN(end_date) min_end_date, MAX(end_date) max_end_date,
              MIN(CASE WHEN (start_date > CURDate()) THEN start_date END) as min_start_date
              FROM cmdb_contract_renewals
              WHERE contract_id in (?) AND status in (?) AND account_id = ?
              AND start_date is not NULL
              AND end_date is not NULL
              GROUP BY contract_id
              )a
            ORDER BY upcoming_date ASC LIMIT 1', HISTORY_KEYS_BY_TOKEN[:current], RENEWAL_TYPE_TOKEN_OPTIONS[:renewal], RENEWAL_TYPE_TOKEN_OPTIONS[:extension], HISTORY_KEYS_BY_TOKEN[:future], @active_contract_ids, [STATUS_KEYS_BY_TOKEN[:approved], STATUS_KEYS_BY_TOKEN[:active], STATUS_KEYS_BY_TOKEN[:esigned]], account_id).first
    license_overview = {
      exp_or_renewal_type: (result[1] == 1) ? 'renewal' : 'expiry',
      exp_or_renewal_date: result[0]
    } if result&.first

    (license_overview || {}).merge({
      total_contract_value: @license_info.amount_spent || 0,
    })
  end

  %i[application_type].freeze.each do |method|
    define_method "#{method}_hash" do
      { id: send(method), name: send("#{method}_name") }
    end
  end

  def status_hash
    { id: status || STATUS_CODES.key(:discovered), name: status_name }
  end

  def user_usage_columns_fixed?
    directory_ref_id.present? && di_software_name_vs_ref_id[directory_ref_id].present? && source_names.map(&:downcase).include?(Software::ApplicationUserConstants::DI_USAGE_SOURCES_BY_APP_NAME[name.downcase])
  end

  def di_software_name_vs_ref_id
    @di_software_name_vs_ref_id = MemoizeUntil.day(:di_software_name_vs_ref_id) do
      Directory::Software.where(name: Software::ApplicationUserConstants::DI_USAGE_APPS).each_with_object({}) do |rec, hash|
        hash[rec.id] = rec.name
      end
    end
  end

  def lookup_name
    di_software_name_vs_ref_id[directory_ref_id]&.downcase
  end

  def mark_for_resync
    update_column(:is_synced_to_central, false)
    BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, account_id)
  end

  def set_workspace
    self[:workspace_id] = Workspace.primary_workspace_display_id if self[:workspace_id].blank?
  end

  def update_installations_count(with_callback = true)
    if with_callback
      update_attribute(:installations_count, application_installations.count)
    else
      update_columns(installations_count: application_installations.count, is_synced_to_central: false)
      BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, account_id)
    end
  end

  def update_users_count(with_callback = true)
    if with_callback
      update_attribute(:users_count, application_users.active.count)
    else
      update_columns(users_count: application_users.active.count, is_synced_to_central: false)
      BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, account_id)
    end
  end

  def update_contract_value
    result = Cmdb::ApplicationInsight.app_vs_contract_value(Account.current, id)
    update_column(:contract_value, result[id])
  end

  def to_liquid
    @application_drop ||= Software::ApplicationDrop.new self
  end

  private

  def update_po_managed_app_items
    return unless saved_changes.key?(:status_id) && saved_changes[:status_id][0] == STATUS_CODES.key(:managed)
    update_purchase_order_items
  end

  def set_alias_name
    self.alias_name = name
  end

  def set_app_status
    self.status_id = Cmdb::Application::STATUS_KEYS_BY_LABELS[:discovered]
  end

  def update_purchase_order_items
    Pom::PurchaseOrderItem.where(item_id: id, item_type_id: 2).update_all({item_type_id: 3, item_id: nil})
  end

  def utc_date
    Time.now.utc.iso8601.to_date
  end

  def update_association_es?
    Ticket::Search::Software.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= Ticket::Search::Software.fetch_custom_write_params(self)
  end

  def saas_ignore_status_restriction
    # Return false if previous status_id is ignored and last_updated_source as system
    return unless allow_ignored_software_status_change?
    errors.add(:base, message: I18n.t("cmdb.applications.errors.ignore_status_change_restricted"), code: :application_ignore_status_change_restricted )
    return false
  end

  def allow_ignored_software_status_change?
    changes.key?(:status_id) && changes[:status_id][0] == STATUS_CODES.key(:ignored) && allow_status_change == false
  end

  # https://github.com/freshdesk/formserv-gem/blob/master/lib/has/field/overridable_methods.rb
  # api provided by formserv to override validation error addition for a field
  def add_error_for_required_data(field)
    super
  end

  def validate_required_fields?
    skip_mandatory_field_check ? false : super
  end
end
