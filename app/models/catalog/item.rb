class Catalog::Item < ApplicationRecord

  include ::SearchConcerns::EsIndex
  include Itil::Search::CatalogElasticSearchMethods
  include Search::ElasticSearchIndex
  include ApplicationHelper
  include Itil::SaveModelChanges
  include Mobile::Actions::Catalog::Item
  include Catalog::LoanedAssetHelper
  include FsRabbitMq::Publisher
  include LookupFields::Constants
  include ::UtilityConcerns::CentralService
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InfraConcerns::BigBrother
  include HttpProxyMethods
  include LookupFields::FieldConstructionMethods
  include Workspace::NonArchivedScope
  include Portal::WorkspaceScope
  include ::InstanceManagement::ConfigurationConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include Search::Association::Index
  include ::SearchConcerns::Esv2CentralSync
  include MultiLingual::OutdateTranslations
  include ::CatalogConcerns::ItemTranslation
  include ::ReferenceForm::DerivedFormMethods
  include Itam::AssetAvailabilityParamsHelper
  include ::CatalogConcerns::CategoryHierarchicalInfo
  include Cache::Memcache::Catalog::Category
  include Catalog::ItemApiMethods

  self.table_name = "catalog_items"
  self.primary_key = :id
  attr_accessor :catalog_item_fields_attributes, :highlight_name,
                :highlight_description, :highlight_short_description, # , :additional_item_id
                :bulk_update, :br_limit

  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :catalog_items
  belongs_to :category, class_name: "Catalog::Category"
  has_many :requested_items, class_name: "Catalog::RequestedItem"
  has_many :catalog_item_fields, -> { order(:position).includes(:picklist_values) }, 
    class_name: "Catalog::ItemField", dependent: :destroy

  has_many :lookup_field_mappings, -> { where(module_id: LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog]) }, class_name: "LookupFieldMapping", foreign_key: :item_id, dependent: :delete_all

  has_many :portal_visible_fields, -> { 
    where(visible_in_portal: true, deleted: false)
    .order(:position).includes(:picklist_values)
  }, class_name: "Catalog::ItemField"

  has_many :visible_fields, -> { 
    where(deleted: false).order(:position).includes(:picklist_values)
  }, class_name: "Catalog::ItemField", dependent: :destroy

  # catalog_item.product will be nil for item_type software
  belongs_to :product, -> (item) {
        where("1 = ?", item.permanent? || item.loaned?)
      }, foreign_key: :product_id, class_name: "Itil::Product"

  # catalog_item.application will be nil for item_type permanent & loaner
  belongs_to :application, -> (item) {
        where("1 = ?", item.software? )
      }, foreign_key: :product_id, class_name: "Cmdb::Application"

  belongs_to :document_template, class_name: 'DocumentTemplate', foreign_key: :template_id, inverse_of: :catalog_items

  has_one :icon, as: :attachable, class_name: 'Itil::Attachment', dependent: :destroy

  has_many :item_mappings, class_name: "Catalog::AdditionalItem", dependent: :delete_all

  has_many :additional_items, class_name: "Catalog::Item", through: :item_mappings, source: :additional

  has_many :as_additional_item_mappings, class_name: "Catalog::AdditionalItem", foreign_key: :additional_item_id
  has_many :group_visibilities, class_name: "Catalog::GroupVisibility", dependent: :destroy

  has_many :requester_group_visibilities, -> { where(group_type: Catalog::GroupVisibility::GROUP_TYPE[:requester_group]) }, class_name: "Catalog::GroupVisibility"
  has_many :agent_group_visibilities, -> { where(group_type: Catalog::GroupVisibility::GROUP_TYPE[:agent_group]) }, class_name: "Catalog::GroupVisibility"
  has_many :agent_workspace_visibilities, -> { where(group_type: Catalog::GroupVisibility::GROUP_TYPE[:agent_workspace]) }, class_name: "Catalog::GroupVisibility", dependent: nil, inverse_of: :item

  has_many :requester_groups, through: :requester_group_visibilities, source: :group, class_name: "Itil::RequesterGroup"
  has_many :agent_groups, through: :agent_group_visibilities, source: :group, class_name: "Group"
  has_many :agent_workspaces, through: :agent_workspace_visibilities, source: :group, class_name: "Workspace"
  has_many :required_catalog_item_fields, -> { where(required: true) }, class_name: "Catalog::ItemField", inverse_of: false

  # this only adds the badge in the IM config set. so if we can add im_parent method, this should ideally show the badge also
  alias_method :im_parent, :category

  belongs_to :ci_type,class_name: "Cmdb::CiType"

  has_many :translations, class_name: 'MultiLingual::TranslatedFieldData', as: :entity, dependent: :destroy

  # ================================================================================================
  # CLIENT ACCESS SYSTEM
  # ================================================================================================
  #
  # This system provides workspace-based client access control for catalog items, allowing items
  # to be restricted to specific clients (workspaces) or made available to all clients.
  #
  # ARCHITECTURE:
  # - Catalog::Item -> Helpdesk::Access (polymorphic, one-to-one)
  # - Helpdesk::Access -> WorkspaceAccesses (one-to-many via access_id)
  # - WorkspaceAccesses -> Workspace (many-to-one via workspace_id)
  #
  # ACCESS TYPES:
  # - :all (0) - Available to all clients (global workspace)
  # - :workspaces (5) - Available to specific clients only
  #
  # USAGE EXAMPLES:
  #
  # Setting Access:
  #   item.applicable_to_workspace_ids = [1]     # All clients
  #   item.applicable_to_workspace_ids = [3, 4]  # Specific clients
  #   item.applicable_to_workspace_ids = []      # No clients
  #
  # Querying Items:
  #   Catalog::Item.accessible_to_client(3)      # Items accessible to workspace 3 (includes global)
  #
  # API Integration:
  #   Catalog::Item.fetch_catalog_items(user, -1)   # Items without restrictions
  #   Catalog::Item.fetch_catalog_items(user, 1)    # All items
  #   Catalog::Item.fetch_catalog_items(user, 3)    # Items for workspace 3
  #
  # Status Checks:
  #   item.accessible_to_all_clients?       # true if available to all
  #   item.accessible_to_client?(3)         # true if workspace 3 can access
  # ================================================================================================

  # Client access control relationship - handles all client applicability
  # Uses workspace mappings for both specific clients and "all clients" (via global workspace ID)
  # @return [Helpdesk::Access, nil] The workspace access control record for this item
  has_one :client_applicability, -> { where access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:workspaces] },
          class_name: 'Helpdesk::Access', as: 'accessible', dependent: :destroy, inverse_of: :accessible

  # Scope to efficiently get workspaces (clients) mapped to this service item
  # Uses JOINs to fetch workspaces through the access system for efficient pagination
  # @return [ActiveRecord::Relation<Workspace>] Scope of workspaces associated with this item
  def mapped_clients
    # If no client access restrictions, return no workspaces
    return Workspace.none if client_applicability.blank?

    # Join through the access system to get associated workspaces
    Workspace.joins(
      "INNER JOIN workspace_accesses ON workspace_accesses.workspace_id = workspaces.display_id " \
      "INNER JOIN helpdesk_accesses ON helpdesk_accesses.id = workspace_accesses.access_id"
    ).where(
      helpdesk_accesses: {
        accessible_type: 'Catalog::Item',
        accessible_id: id,
        access_type: Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:workspaces]
      }
    ).where.not(workspaces: { state: Workspace::WORKSPACE_STATE[:archived] }) # Other than archived workspaces
  end

  # ================================================================================================
  # CLIENT ACCESS SCOPES
  # ================================================================================================

  # Combined scope for client accessibility based on workspace_id parameter:
  #
  # When workspace_id is -1:
  #   Returns items accessible to NO client:
  #   - Items that don't have any helpdesk::access mapping at all
  #
  # When workspace_id is NOT -1:
  #   Returns items accessible to specific workspace(s) based on client access rules:
  #   - Items with workspace_access entry for GLOBAL_WORKSPACE_DISPLAY_ID (available to all clients)
  #   - Items with workspace_access entry for the specific workspace_id(s) (client-specific items)
  #   Note: Items with NO workspace_access entries are not accessible to anyone
  #
  # @param workspace_id [Integer, String, Array] The workspace display_id(s) to check accessibility for, or -1 for no client
  # @return [ActiveRecord::Relation] Items accessible to the workspace(s) or no client
  # @example
  #   Catalog::Item.accessible_to_client_msp(-1) # Items accessible to no client
  #   Catalog::Item.accessible_to_client_msp(3) # All items accessible to workspace 3 (global + client-specific)
  #   Catalog::Item.accessible_to_client_msp([3, 4]) # All items accessible to workspaces 3 or 4 (global + client-specific)
  strategic_scope :accessible_to_client
  scope :accessible_to_client_msp, ->(workspace_id) {
    workspace_ids = Array.wrap(workspace_id).compact
    if workspace_ids.include?(-1)
      # Items that are applicable to no client:
      # Items that don't have any helpdesk::access mapping at all

      # Items without client_applicability (no helpdesk::access mapping)
      without_client_applicability = left_outer_joins(:client_applicability)
                                        .where(helpdesk_accesses: { id: nil })
      without_client_applicability
    elsif workspace_ids == [0]
      none
    else
      # Normalize workspace_id to array and always include global workspace
      workspace_ids << Workspace::GLOBAL_WORKSPACE_DISPLAY_ID unless workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

      joins(client_applicability: :applicable_to_workspace_accesses)
        .where(workspace_accesses: { workspace_id: workspace_ids })
    end
  }

  # ================================================================================================
  # CLIENT ACCESS CLASS METHODS
  # ================================================================================================
  # Collect all clients (workspaces) that have access to a specific service item
  #
  # @param item_id [Integer] The catalog item ID
  # @return [Array<Workspace>] List of workspaces that can access this item
  # @example
  #   Catalog::Item.clients_for_service_item(123)
  #   # => [Workspace<3>, Workspace<4>] for specific clients
  #   # => [All non-archived workspaces] for "All clients" items
  #   # => [] for items with no access configuration
  def self.clients_for_service_item(item_id)
    item = find_by(id: item_id)
    return [] unless item

    if item.accessible_to_all_clients?
      Workspace.where.not(state: Workspace::WORKSPACE_STATE[:archived])
    else
      item.clients_for_service_item
    end
  end

  # ================================================================================================
  # CLIENT ACCESS INSTANCE METHODS
  # =======================================c=========================================================

  # Sets the workspace IDs that this catalog item should be applicable to
  # Creates the necessary access structure if it doesn't exist
  #
  # @param ids [Array<Integer>] Array of workspace display_ids
  # @return [void]
  # @example
  #   item.applicable_to_workspace_ids = [1]     # All clients (global)
  #   item.applicable_to_workspace_ids = [3, 4]  # Specific clients
  #   item.applicable_to_workspace_ids = []      # No clients
  def applicable_to_workspace_ids=(ids)
    if ids.present? && !ids.include?('')
      if client_applicability.blank?
        build_client_applicability
        client_applicability.save!
      end
      client_applicability.applicable_to_workspace_ids = ids
    else
      remove_client_applicability if client_applicability
    end
  end

  # Returns the workspace IDs that this catalog item is applicable to
  # Excludes archived workspaces from the result
  #
  # @return [Array<Integer>] Array of workspace display_ids
  # @example
  #   item.applicable_to_workspace_ids  # => [3, 4]
  def applicable_to_workspace_ids
    non_archived_applicable_to_workspace_accesses.map(&:workspace_id)
  end

  # Returns the WorkspaceAccesses records for this item's client applicability
  #
  # @return [Array<WorkspaceAccesses>, nil] The workspace access records
  # @example
  #   item.applicable_to_workspace_accesses  # => [WorkspaceAccesses<1>, WorkspaceAccesses<2>]
  def applicable_to_workspace_accesses
    client_applicability&.applicable_to_workspace_accesses
  end

  # Returns the actual Workspace objects that this catalog item is applicable to
  # Excludes archived workspaces and handles nil cases gracefully
  #
  # @return [Array<Workspace>] Array of workspace objects
  # @example
  #   item.clients_for_service_item  # => [Workspace<3>, Workspace<4>]
  def clients_for_service_item
    applicable_to_workspace_accesses&.includes(:workspace)&.map(&:workspace)&.compact || []
  end

  # Returns non-archived workspace access records for this item
  # Filters out any workspace accesses where the workspace is archived or nil
  #
  # @return [Array<WorkspaceAccesses>] Non-archived workspace access records
  # @private
  def non_archived_applicable_to_workspace_accesses
    applicable_to_workspace_accesses&.includes(:workspace)&.select { |access| access.workspace.present? && !access.workspace.archived? } || []
  end

  # Checks if this catalog item is accessible to all clients
  # An item is accessible to all clients if:
  # - It includes the global workspace ID in its applicable workspaces
  #
  # @return [Boolean] true if accessible to all clients, false otherwise
  # @example
  #   item.accessible_to_all_clients?  # => true (for global items)
  def accessible_to_all_clients?
    applicable_to_workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  # Checks if this catalog item is accessible to a specific client workspace
  #
  # @param workspace_id [Integer, String] The workspace display_id to check
  # @return [Boolean] true if accessible to the specified client, false otherwise
  # @example
  #   item.accessible_to_client?(3)  # => true if workspace 3 can access this item
  def accessible_to_client?(workspace_id)
    accessible_to_all_clients? || applicable_to_workspace_ids.include?(workspace_id)
  end

  # ================================================================================================

  accepts_nested_attributes_for :group_visibilities, update_only: true
  accepts_nested_attributes_for :item_mappings, allow_destroy: true
  accepts_nested_attributes_for :icon, allow_destroy: true
  accepts_nested_attributes_for :client_applicability, allow_destroy: true

  scope :active, -> { where(deleted: false) }

  strategic_scope :visible
  scope :visible_itsm, -> {
    query = where(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      .joins(:workspace)
      .where('workspaces.state != ?', Workspace::WORKSPACE_STATE[:archived])
    query.where('catalog_items.workspace_id IN (?)', Workspace.fetch_accessible_workspace_ids)
  }

  scope :visible_msp, -> {
    query = where(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      .joins(:workspace)
      .where('workspaces.state != ?', Workspace::WORKSPACE_STATE[:archived])
    query.where('catalog_items.workspace_id = ?', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  }

  scope :published_items, -> { where(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
                                 .joins(:workspace)
                                 .where('workspaces.state != ?', Workspace::WORKSPACE_STATE[:archived])}

  scope :workspace_visible, -> {
      joins(:workspace).where('workspaces.state != ?', Workspace::WORKSPACE_STATE[:archived])
  }
  scope :loaner, -> { where(item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]) }
  scope :permanent, -> { where(item_type: Catalog::ItemConstants::ITEM_TYPE[:permanent]) }
  scope :software, -> { where(item_type: Catalog::ItemConstants::ITEM_TYPE[:software]) }
  scope :sla_items, -> { where(item_type: Catalog::ItemConstants::ITEM_TYPE.values_at(:permanent, :software, :document)) }
  scope :exclude, lambda { |display_ids|
    return unless display_ids.present?
    where("catalog_items.display_id not in (?)", display_ids.split(','))
  }
  scope :search_by_name, lambda{ |term|
    return unless term.present?
    query = ActiveRecord::Base.send(:sanitize_sql_array, ['catalog_items.name like ?', "%#{term}%"])
    where(query)
  }

  # Enhanced scope to filter items visible to a user with optional client workspace filtering
  #
  # @param user [User] The user to check visibility for
  # @param columns [String, nil] Specific columns to select (defaults to all catalog_items columns)
  # @param force_visibility_for_admin [Boolean] Whether to force visibility for admin users (defaults to false and used from support portal for MSP)
  # @return [ActiveRecord::Relation, nil] Visible catalog items or nil for admin users
  # @example
  #   Catalog::Item.visible_to_user(user)              # Standard visibility
  scope :visible_to_user, -> (user, columns = nil, force_visibility_for_admin = false) do
    return if !force_visibility_for_admin && user.agent? && user.admin_tasks
    query = select("DISTINCT(catalog_items.id), #{columns || 'catalog_items.*'}")
              .joins("LEFT OUTER JOIN catalog_group_visibilities ON catalog_group_visibilities.item_id = catalog_items.id AND catalog_group_visibilities.account_id = catalog_items.account_id")

    if user.agent?
      query.where(Catalog::UserVisibilityHelper.item_agent_vis_query(user))
    else
      query.where(Catalog::UserVisibilityHelper.item_requester_vis_query(user))
    end
  end

  strategic_scope :popular_services
  scope :popular_services_itsm, lambda { |limit = 5, _workspace_id = nil, _force_visibility_for_admin = false|
    popular_ids = Catalog::PopularItems.ids
    active
    .visible
    .visible_to_user(User.current)
    .where(id: popular_ids)
    .order(Arel.sql("FIELD(catalog_items.id, #{popular_ids.join(',')})"))
    .limit(limit)
  }

  scope :popular_services_msp, lambda { |limit = 5, applicable_to_workspace_id = 1, force_visibility_for_admin = false|
    popular_ids = Catalog::PopularItems.ids
    active
    .visible
    .accessible_to_client(applicable_to_workspace_id)
    .visible_to_user(User.current, nil, force_visibility_for_admin)
    .where(id: popular_ids)
    .order(Arel.sql("FIELD(catalog_items.id, #{popular_ids.join(',')})"))
    .limit(limit)
  }

  scope :list_catalog_items, -> {
    select('catalog_items.*,catalog_categories.name as category_name')
      .joins("INNER JOIN catalog_categories ON catalog_categories.id = catalog_items.category_id")
      .where("catalog_items.deleted=false")
  }

  scope :items_count_per_template, ->(template_ids) {
    where(template_id: template_ids)
      .group(:template_id)
      .count
  }

  scope :first_item_per_template, ->(template_ids) {
    subquery = select('template_id, MIN(id) AS id')
                 .where(template_id: template_ids)
                 .group(:template_id)

    joins("JOIN (#{subquery.to_sql}) sub ON catalog_items.template_id = sub.template_id AND catalog_items.id = sub.id")
      .select(:id, :display_id, :template_id, :name)
  }

  validates_presence_of :name
  validates_uniqueness_of :name, scope: [:account_id, :category_id, :deleted], case_sensitive: false 
  validate :asset_availability
  validates :visibility, inclusion: { in: Catalog::ItemConstants::VISIBILITY_NAMES_BY_KEY.keys }, allow_nil: true

  before_save :reset_attachment_mandatory, if: :attachment_visibility_changed?
  before_save :reset_auto_gen_document, if: :template_id_changed?
  before_update :check_type_conversion
  after_save :category_visiblity
  after_update :remove_additional_items
  after_update :update_group_visibilities, if: :saved_change_to_category_id?
  after_update :destroy_group_visibilities, if: :saved_change_to_deleted?

  after_destroy :category_visible_items_check, :destroy_parent_item_mappings
  after_commit :reload_item, on: :create
  after_commit :remove_field_configurations, on: [:destroy]
  after_commit :clear_picklists_cache, on: [:create, :update]
  after_commit :check_and_update_indices, on: :update
  after_commit :hard_delete_fields, on: :update, unless: :destroyed_or_bulk_update?
  after_commit :clear_complex_form_cache
  after_commit :populate_field_configurations, on: [:update]
  after_commit :set_business_rule_limit
  alias_attribute :application_id, :product_id
  alias_attribute :estimated_delivery, :delivery_time
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) {  instance.safe_send(:format_api_name) }

  validate :managed_application, if: Proc.new { software? && application_id_changed? }

  # central_publishable central_target: :catalog_item, blueprint: Catalog::ItemBlueprint
  central_publishable central_target: :catalog_item, blueprint: Catalog::ItemBlueprint
  clear_stale_translations
  after_commit :populate_field_api_name, on: :create
  xss_sanitize  only: [:name,:short_description,:description], plain_sanitizer: [:name,:short_description],html_sanitize: [:description]

  CUSTOM_DB_COLUMNS = {
    varchar_255: { column_name: 'string_ri_',      column_limits: 50 },
    integer_11:  { column_name: 'integer_ri_',      column_limits: 10 },
    date_time:   { column_name: 'datetime_ri_',     column_limits: 10 },
    tiny_int_1:  { column_name: 'boolean_ri_',  column_limits: 25 },
    text:        { column_name: 'text_ri_',     column_limits: 10 },
    decimal:     { column_name: 'decimal_ri_',     column_limits: 10 },
    bigint:      { column_name: 'bigint_ri_',   column_limits: 10 },
    lf_bigint:   { column_name: 'lf_bigint_',  column_limits: 10},
    msf_ri: {column_name: 'msf_ri_',  column_limits: 20},
    mediumtext: { column_name: 'richtext_ri_', column_limits: 5 },
    attachment_ri: { column_name: 'attachment_ri_', column_limits: 10 }
  }.freeze

  CONTENT_LIMIT = 2000
  CUSTOM_ADDITIONAL_DB_COLUMNS = {
    varchar_255: { column_name: 'string_ri_', start_value:51, column_limits: 70 },
    tiny_int_1:  { column_name: 'boolean_ri_', start_value:26, column_limits: 35 },
  }.freeze

  CUSTOM_FIELDS_SUPPORTED = [
    :custom_text,
    :custom_dropdown,
    :custom_checkbox,
    :custom_paragraph,
    :custom_date_time,
    :custom_number,
    :custom_decimal,
    :custom_big_number,
    :custom_lookup_bigint,
    :custom_url,
    :custom_static_rich_text,
    :custom_rich_text,
    :custom_attachment
  ].freeze

  FORM_OPTIONS = {
    unique_attributes: 'name',
    ng_identifier: 'form_id',
    formula_fields_validation_type: 'weak'
  }.freeze

  CUSTOM_DB_COLUMN_LIMITS = CUSTOM_DB_COLUMNS.transform_values { |info| info[:column_limits] }.freeze
  CUSTOM_ADDITIONAL_DB_COLUMN_LIMITS = CUSTOM_ADDITIONAL_DB_COLUMNS.transform_values { |info| info[:column_limits] }.freeze

  CUSTOM_FIELD_DB_COLUMN_TYPE_OVERRIDES = {
    custom_url: 'varchar_255'.to_sym,                   # custom_url maps to varchar_255
    custom_date: 'date_time'.to_sym,                    # custom_date maps to date_time columns
    nested_field: 'varchar_255'.to_sym,                 # nested_field should be treated same as custom_dropdown, using varchar_255
    custom_dependent: 'varchar_255'.to_sym,             # custom_dependent should be treated same as custom_dropdown, using varchar_255
    custom_lookup_bigint: 'lf_bigint'.to_sym,           # custom_lookup_bigint uses lf_bigint columns
    custom_multi_select_dropdown: 'msf_ri'.to_sym,      # custom_multi_select_dropdown uses msf_ri columns
    custom_multi_lookup: 'msf_ri'.to_sym,               # custom_multi_lookup uses msf_ri columns
    custom_rich_text: 'mediumtext'.to_sym,              # custom_rich_text uses mediumtext columns
    custom_attachment: 'attachment_ri'.to_sym              # custom_attachment uses attachment columns
  }.freeze

  EXTENDED_SUPPORTED_FIELDS = (CUSTOM_FIELDS_SUPPORTED + [:custom_multi_select_dropdown, :custom_dependent])
    .filter_map do |field_type|
      next if field_type == Catalog::ItemConstants::CUSTOM_BIG_NUMBER_SYM
      (field_type == Catalog::ItemConstants::CUSTOM_DATE_TIME_SYM) ? Catalog::ItemConstants::CUSTOM_DATE_SYM : field_type
    end.freeze

  acts_as_form field_class: 'Catalog::ItemFormField',
               form_id: 'catalog_item_form_id',
               legacy_field_types_support: true
  after_save :fields_save, unless: :destroyed_or_bulk_update?# overriding acts_as_form gem's fields_save callback
  include LookupFields::LegacyConstants
  include ::Formserv::FormFieldCentralMethods

  def configuration_label
    name
  end

  class << self
    def as_blueprint(options = {})
      Catalog::ItemBlueprint.render_as_json(where(nil), options)
    end

		def find_by_param(token)
      where(display_id: token).first || raise(ActiveRecord::RecordNotFound)
		end

    #Fetching catalog items(id,name) as single MySQL object,instead of individual Active Record object, to avoid space complexity.
    def get_catalog_items(account)
      ActiveRecord::Base.execute("select id,name from catalog_items where account_id = ? and workspace_id = ? and deleted = 0 and visibility = ? order by name",
        account.id, Workspace.current.display_id, Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s)
    end

    def frequently_requested(workspace_id: nil, limit: 5, force_visibility_for_admin: false)
      popular_services(limit, workspace_id, force_visibility_for_admin).includes(:category, :icon)
    end

    def get_additional_field_details
      return CUSTOM_DB_COLUMN_NAMES_BY_FIELD_TYPE_KEY_ADDITIONAL if const_defined?(:CUSTOM_DB_COLUMN_NAMES_BY_FIELD_TYPE_KEY_ADDITIONAL)
      new_additional_columns = pick_field_types_from_default.each_with_object({}) do |arr, hsh|
        next if (value_start = CUSTOM_ADDITIONAL_DB_COLUMNS[arr[1]]).nil?
        hsh[arr[2]] = (value_start[:start_value]..(value_start[:start_value] + value_start[:column_limits] - 1)).collect {|n| "#{value_start[:column_name]}#{n}"}
      end
      existing_columns = CUSTOM_DB_COLUMN_NAMES_BY_FIELD_TYPE_KEY.deep_dup
      existing_columns.each {|k,v| v.concat(new_additional_columns[k]) if new_additional_columns.has_key?(k)}
      const_set(:CUSTOM_DB_COLUMN_NAMES_BY_FIELD_TYPE_KEY_ADDITIONAL, existing_columns)
    end

    def private_items_present?
      where(agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level]).or(where(group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level])).exists?
    end

    def preload_full_translations(items: , user_language: I18n.locale)
      return unless MultiLingual::TranslationService.should_translate?
      ActiveRecord::Associations::Preloader.new(records: Array(items), associations: :translations, scope: MultiLingual::TranslatedFieldData.translations_for_entity(name, user_language)).call
    end
  end

  # removed as part of [FS-835]
  # def item_icon_attributes=(attributes)
  #   return build_icon(attributes) if icon.nil?
  #   self.updated_at = Time.zone.now #to support icon change alone since icons are stored in memcache
  #   icon.update(attributes)
  # end

  #Paperclip Gem started post_processing after the content is assigned.The attachable_type only assigned after the content is assigned.
  #But attachable_type is needed for post_processing.So changed the assignment order using the below hack.
  #attachable_type and content are attributes of icon
  def icon_attributes=(icon_attr)
    super({attachable_type: self.class.name}.merge!(icon_attr))
  end

  def destroyed_or_bulk_update?
    deleted? || destroyed? || bulk_update
  end

  def category_name
    category.try(:name)
  end

  def is_requested?
    self.requested_items.exists?
  end

  def is_cost_visible?
    self.cost_visibility?
  end

  def is_delivery_time_visible?
    self.delivery_time_visibility?
  end

  def is_quantity_visible?
    quantity_visibility?
  end

  def is_attachment_visible?
    attachment_visibility?
  end

  def icon_name=(value)
    value = value.blank? ? nil : value.gsub(/^service-catalog-/,'')
    super(RailsFullSanitizer.sanitize(value))
  end

  def icon_name
    "service-catalog-#{self[:icon_name] ? self[:icon_name] : 'services-default'}"
  end

  def create_field(field = {}, save_flag = true)
    field = super
    push_field_action_to_central(field, :create) if save_flag && field.errors.empty?
    field
  end

  def update_field(field_id, field_details, save_flag = true)
    field = super
    if field.present? && save_flag && field.errors.empty?
      operation = field.deleted ? :destroy : :update
      push_field_action_to_central(field, operation)
    end
    field
  end

  #  existing mapped group for corresponding item will not build
  # Meta method for agent and requester group visibilities
  Catalog::ItemConstants::VISIBILITY_GROUP_TYPE.each do |type|
    define_method "#{type}_group_visibilities=" do |group_ids|
      available_groups = send("#{type}_group_visibilities").map(&:group_id)
      new_groups = group_ids.values.flatten.map(&:to_i)
      #  deletion of existing mapped group which has been deleted
      # deleted instead of destroyed to avoid es_index callback for each item
      send("#{type}_group_visibilities").each { |g| g.delete unless new_groups.include? g.group_id }
      #  building newly mapped group to item
      new_groups.each { |grp| send("#{type}_group_visibilities").build(group_id: grp) unless available_groups.include? grp }
    end
  end

  def agent_workspace_visibilities=(workspace_ids_hash)
    existing_ws = agent_workspace_visibilities.map(&:group_id)
    new_ws = workspace_ids_hash.values.flatten.map(&:to_i)
    agent_workspace_visibilities.each { |awv| awv.delete unless new_ws.include? awv.group_id }
    new_ws.each { |ws_id| agent_workspace_visibilities.build(group_id: ws_id) unless existing_ws.include? ws_id }
  end

  #  existing aditional item for the corresponding item will not build
  # def additional_catalog_items_attributes=(attributes)
  #   items = attributes.scan(/\d+/)
  #   default_additional_items = self.additional_catalog_items.map(&:additional_item_id)
  #     unless items.size.zero?
  #       items.each do |i|
  #         self.additional_catalog_items.build(:additional_item_id => i) unless default_additional_items.include? i
  #       end
  #     end
  #  end

  def to_esv2_json
    mlist = [
      :agent_workspace_visibilities_workspace_id,
      :group_visibilities_group_id,
      :agent_group_visibilities_group_id,
      :group_visibilities_item_id
    ]

    to_json(
      root: false,
      tailored_json: true,
      only: indexed_catalog_attributes,
      methods: mlist
    )
  end

  def group_visibilities_group_id
    requester_group_visibilities.map(&:group_id)
  end

  def agent_group_visibilities_group_id
    agent_group_visibilities.map(&:group_id)
  end

  def group_visibilities_item_id
    group_visibilities.map(&:item_id)
  end

  def agent_workspace_visibilities_workspace_id
    agent_workspace_visibilities.map(&:group_id)
  end

  def description_text
    Nokogiri::HTML(description).text
  end

  # icon_url don't add asset_host when executed in bg_worker so adding host param to cdn_url method.
  def icon_url(expiry: 5.minutes.to_i)
    icon ? icon.expiring_url(:medium, expiry) : AssetHelper.cdn_url(icon_absolute_path, {host: asset_host_url})
  end

  def to_param
    display_id ? display_id.to_s : nil
  end

  def cost_in_dollars #should it be this way or cost setter method???
    "#{"%.2f" % self.cost.to_f}" if self.cost
  end

  # Return formatted currency only if cost is present and cost_visibility is true
  # If the currency symbol is $ and cost is 100, then it will return as "$100.00"
  def cost_for_portal
    "#{"%.2f" % cost.to_f}" if is_cost_visible? && cost
  end

  def delivery_time_for_portal
    delivery_time if is_delivery_time_visible? && delivery_time
  end

  def to_liquid
    @item_drop ||= Itil::CatalogItemDrop.new self
  end

  def configs
    val = read_attribute(:configs)
    val.is_a?(String) ? JSON.parse(val) : val
  end

  def configs=(value)
    write_attribute(:configs,value.to_json) unless value.nil?
  end

  Catalog::ItemConstants::ITAM_FULFILL_CONFIG_ATTRIBUTES.each do |attr|
    define_method(attr) do
      config = configs || {}
      value = config.dig(attr.to_s)
      value.present? ? value.to_i : nil
    end

    define_method("#{attr}=") do |value|
      config = configs || {}
      config[attr.to_s] = value
      self.configs = config
    end
  end

  def subject
    config = self.configs
    (config.present? && config["subject"].present?) ? config["subject"] : "Request for {{requested_for}} : {{item.name}}".freeze
  end

  def auto_gen_document
    ((configs || {})['auto_gen_document'] || false)
  end

  def esign_document?
    return false if document_template.blank?

    document_template.esign_template?
  end

  def all_doc_placeholders_mapped?
    mandatory_document_placeholders.all? { |placeholder| get_placeholder_value_from_mapping(placeholder).present? }
  end

  # @returns { "{{placeholder}}" => ['value', true] } when esm_doc_list_view? flag is OFF
  def placeholder_mappings
    (configs || {})['placeholder_mappings'] || {}
  end

  def template_field_mappings
    mappings = (configs || {})['template_field_mappings'] || {}
    return mappings if mappings.blank?

    # Deep dup to avoid mutating stored configs
    duplicated_mappings = mappings.deep_dup
    ensure_lookup_and_dropdown_values(duplicated_mappings)
  end

  # When flag is ON: reads from template_field_mappings (new format)
  # When flag is OFF: reads from placeholder_mappings (old format)
  # If placeholder is nil, returns all placeholder values as an array
  def get_placeholder_value_from_mapping(placeholder)
    return nil if placeholder.blank?
    use_template_field_mappings = Account.current&.esm_doc_list_view?

    if use_template_field_mappings
      field_name = placeholder
      return nil if field_name.blank?
      field_config = template_field_mappings[field_name]
      return nil unless field_config.is_a?(Hash)
      field_config['value']
    else
      placeholder_mappings[placeholder]&.first
    end
  end

  def get_all_placeholder_values_from_mapping
    use_template_field_mappings = Account.current&.esm_doc_list_view?
    if use_template_field_mappings
      template_field_mappings.values.filter_map { |fc| fc['value'] if fc.is_a?(Hash) }
    else
      placeholder_mappings.values.map(&:first)
    end
  end

  def mandatory_document_placeholders
    return [] if document_template.blank?
    document_template.mandatory_placeholders(self)
  end

  def all_mandatory_placeholders_resolved?(resolved_properties)
    mandatory_document_placeholders.all? { |key| resolved_properties[key].present? }
  end

  def auto_gen_document=(value)
    value = value.to_bool if value.is_a?(String)
    config = configs || {}
    config['auto_gen_document'] = value
    self.configs = config
  end

  def subject=(value)
    config = self.configs
    config.present? ? config["subject"] = value : config = {"subject" => value}
    self.configs=config
  end

  def requested_for
    if configs.present? && configs['requested_for'].present?
      config_data = configs['requested_for'].deep_dup
    elsif ::Config.requested_for&.config.present?
      config_data = ::Config.requested_for.config['requested_for'].deep_dup
    else
      config_data = { 'conditions' => '[]', 'data_source' => DATA_SOURCES_BY_TOKEN[:all_users].to_s, 'override_config' => true }
    end
    if inline_credentials?(config_data)
      auth_value = config_data.dig('api_config', 'authentication', 'auth_value')
      config_data['api_config']['authentication']['auth_value'] = decrypt(auth_value) if auth_value.present?
    end
    config_data
  end

  def requested_for=(value)
    parsed_value = value.is_a?(String) ? JSON.parse(value) : value
    config = configs || {}
    if inline_credentials?(parsed_value)
      auth_value = parsed_value.dig('api_config', 'authentication', 'auth_value')
      parsed_value['api_config']['authentication']['auth_value'] = encrypt(auth_value) if auth_value.present?
    end
    if parsed_value.dig('override_config')
      config['requested_for'] = parsed_value
    else
      ::Config.requested_for = { 'requested_for' => parsed_value }
      config.delete('requested_for') if config.present? && config['requested_for'].present?
    end
    self.configs = config
  end

  def doc_template=(value)
    return if value.blank? || document_template.blank?
    parsed_value = value.is_a?(String) ? JSON.parse(value) : value
    config = configs || {}

    if Account.current&.esm_doc_list_view?
      config['template_field_mappings'] = build_template_field_mappings(parsed_value)

      mandatory_field_names = document_template.mandatory_placeholders(self)
      config['auto_gen_document'] = false if mandatory_field_names.any? do |field_name|
        field_config = config['template_field_mappings']&.dig(field_name)
        next true if field_config.blank?
        value = field_config['value']
        value.nil? || value == ""
      end
    else
      mappings = parsed_value.transform_values { |(first, *rest)| [RailsFullSanitizer.sanitize(first), *rest] }
      mandatory_placeholders = document_template.placeholders.select do |placeholder|
        mappings[placeholder].blank? || mappings[placeholder][1]
      end
      config['placeholder_mappings'] = mappings
      config['auto_gen_document'] = false if mandatory_placeholders.any? { |placeholder| mappings[placeholder]&.first.blank? }
      # TODO: remove during esm_doc_list_view flag cleanup - live sync mappings for new key when flag is not enabled
      config['template_field_mappings'] = build_template_field_mappings(mappings, from_placeholder_format: true)
    end
    self.configs = config
  end

  def build_template_field_mappings(mappings, from_placeholder_format: false)
    return {} unless document_template.present? && document_template.form.present?

    if from_placeholder_format
      build_mappings_from_placeholders(mappings)
    else
      build_mappings_from_config(mappings)
    end
  end

  def build_mappings_from_placeholders(mappings)
    default_field_type = DocumentTemplateForm::TYPE_TO_NAME[1]
    document_template.form.fields.each_with_object({}) do |form_field, result|
      placeholder = "{{#{form_field.label}}}"
      mapping = mappings[placeholder]
      next if mapping.blank?

      result[form_field.name] = { "type": default_field_type, "value": RailsFullSanitizer.sanitize(mapping[0]) }
    end
  end

  def build_mappings_from_config(mappings)
    mappings.each_with_object({}) do |(field_name, field_config), result|
      next unless field_config.is_a?(Hash)

      sanitized_config = field_config.dup
      sanitized_config['value'] = RailsFullSanitizer.sanitize(sanitized_config['value']) if sanitized_config['value'].is_a?(String)
      result[field_name] = sanitized_config
    end
  end

  def ensure_lookup_and_dropdown_values(mappings)
    return mappings unless document_template.present? && document_template.form.present?

    property_resolver = ::DocumentGenerator::Services::PropertyResolver.new(nil, {}, {})

    mappings.each do |field_name, field_config|
      process_field_config(field_name, field_config, property_resolver)
    end

    mappings
  end

  def process_field_config(field_name, field_config, property_resolver)
    return unless field_config.is_a?(Hash) && field_config['id'].present?

    form_field = document_template.form.fields.find { |f| f.name == field_name }
    return unless form_field

    field_type = DocumentTemplateForm::TYPE_TO_NAME[form_field.type]&.to_s

    case field_type
    when DocumentTemplateForm::LOOKUP_FIELD_TYPE.to_s
      ensure_lookup_display_value(field_config, form_field, property_resolver)
    when DocumentTemplateForm::DROPDOWN_FIELD_TYPE.to_s
      ensure_dropdown_choice_value(field_config, form_field)
    end
  end
  def ensure_lookup_display_value(field_config, form_field, property_resolver)
    lookup_id   = field_config['id']
    data_source = form_field.field_options&.dig('data_source')

    return if data_source.blank?
    expected_value =
      property_resolver.get_expected_display_value(
        lookup_id,
        data_source.to_i,
        form_field
      )

    field_config['value'] = expected_value.presence if expected_value.present?
  end
  def ensure_dropdown_choice_value(field_config, form_field)
    choice_id = field_config['id']
    choices = form_field.choices
    return if choices.blank?
    choice = choices.find { |c| c.id == choice_id }
    form_field_type = DocumentTemplateForm::TYPE_TO_NAME[form_field.type].try(:to_s)
    # Set value only when field_config was stored with a different data type than the current form field (e.g. field was changed from text to dropdown)
    # 1. Clear the value if types match and there's no new choice
    field_config['value'] = '' if choice.nil? && field_config['type'] == form_field_type
    # 2. Otherwise, update with the choice value or keep the current one
    field_config['value'] = choice&.value || field_config['value']
  end
  def doc_template
    Account.current&.esm_doc_list_view? ? template_field_mappings : placeholder_mappings
  end

  def placeholder_to_field_name_map
    return {} unless document_template.present? && document_template.form.present?

    document_template.form.fields.each_with_object({}) do |field, map|
      placeholder = "{{#{field.label}}}"
      map[placeholder] = field.name
    end
  end

  def signature_list
    config = configs
    (config.present? && config['signature_list'].present?) ? config['signature_list'] : []
  end

  def signature_list=(value)
    return if value.blank?
    parsed_value = value.is_a?(String) ? JSON.parse(value) : value
    config = configs || {}
    config['signature_list'] = parsed_value
    self.configs = config
  end

  def attachment_mandatory
    is_attachment_visible? && ((configs || {})['attachment_mandatory'] || false)
  end

  def attachment_mandatory=(value)
    config = configs || {}
    config.merge!({ 'attachment_mandatory' => value.to_bool })
    self.configs = config
  end

  def reset_attachment_mandatory
    self.attachment_mandatory = '0' unless is_attachment_visible?
  end

  def reset_auto_gen_document
    self.auto_gen_document = false if template_id.nil?
  end

  def as_json(options = {},deep=false)
    return super options unless options[:tailored_json].blank?
    options[:except] = [:account_id, :service_form_id, :version, :serialized_form]
    if deep
      options[:root] = :catalog_item
      json_hash = super options
      json_hash.dig(:catalog_item, 'configs')&.except!('requested_for')
      json_hash[:catalog_item][:additional_item] = fetch_additional_items(options[:user],options[:requester]).inject([]) do |arr, item|
        item_json = item.as_json
        item_json[:custom_fields] = item.formserv_item_fields(options[:requester]).as_json({old_format: true, requester: options[:requester]})
        arr << item_json
      end
      json_hash[:catalog_item][:custom_fields] = custom_field_as_json(options)
      json_hash[:catalog_item][:category_name] = category_name if formula_or_attachment_field_supported?
      # Include client applicability for frontend
      json_hash[:catalog_item][:applicable_to_workspace_ids] = applicable_to_workspace_ids if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('can_see_workspace_fields')
      return json_hash
    else
      json_hash = super options
      # Include client applicability for frontend
      json_hash["item"]["applicable_to_workspace_ids"] = applicable_to_workspace_ids if WorkspaceStrategies::Helpers::ServiceCatalog.fetch('can_see_workspace_fields')
      return json_hash["item"]
    end
  end

  def as_blueprint(options = {})
    Catalog::ItemBlueprint.render_as_json(self, options)
  end

  def custom_item_fields(requester = false)
    requester ?  portal_visible_fields : visible_fields
  end

  def item_type_hash
    { id: item_type, name: Catalog::ItemConstants::ITEM_TYPE_BY_KEY[item_type] }
  end

  def loaned?
    item_type == Catalog::ItemConstants::ITEM_TYPE[:loaner]
  end

  def permanent?
    item_type == Catalog::ItemConstants::ITEM_TYPE[:permanent]
  end

  def software?
    item_type == Catalog::ItemConstants::ITEM_TYPE[:software]
  end

  def document?
    item_type == Catalog::ItemConstants::ITEM_TYPE[:document]
  end

  def icon_detail
    icon ? {:name => icon.content_file_name,:type => icon.content_content_type, :url => icon.attachment_url_for_api} : {:name => "#{self[:icon_name] || 'services-default'}.png", :type => "image/png".freeze,:url => AssetHelper.cdn_url("cdn-ignored/sprites/service-catalog/#{self[:icon_name] || 'services-default'}.png")}
  end

  def fs_visible_fields
    visible_fields = fields.select { |field| field.custom and !field.deleted and !field.archived? }
    reject_archived_child_fields(visible_fields)
  end

  def fs_portal_visible_fields
    visible_fields = fields.select { |field| field.custom and !field.deleted and !field.archived? and field.field_options[:displayed_to_requester] == "true".freeze }
    reject_archived_child_fields(visible_fields)
  end

  def fs_portal_requester_visible_fields
    visible_fields = fields.select { |field| field.custom && !field.deleted && field.field_options[:displayed_to_requester] == "true".freeze }
    reject_archived_child_fields(visible_fields)
  end

  def fs_portal_editable_fields
    fs_portal_visible_fields.select { |field| (field.field_options[:requester_can_edit] == "true".freeze and field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT) || field.formula_field? } # to remove the content fields since its not editable ideally
  end

  def requester_can_edit_fields
    editable_fields = fields.select { |field| field.custom && !field.deleted && field.requester_can_edit? && !field.archived? }
    reject_archived_child_fields(editable_fields)
  end

  def formserv_item_fields(requester = false)
     requester ? fs_portal_visible_fields : fs_visible_fields
  end

  def agent_fields
    fs_visible_fields
  end

  # exclude archived fields
  def fs_non_archived_fields
    unarchived_fields = fields.select { |field| !field.archived? }
    reject_archived_child_fields(unarchived_fields)
  end

  # exclude deleted_fields
  def fs_active_fields
    fields.select { |field| field.custom and !field.deleted }
  end

  def all_agent_fields(t_flag = false, data_source = nil, bo_id = nil)
    self.fields.each_with_object([]) do |field, res|
      field.apply_translations_to_label_and_choices if t_flag
      res << field if field.custom && !field.deleted && !field.archived? && data_source?(field, data_source, bo_id)
      res.concat(field.sec_fields_with_content_fields) if field.has_section? && data_source.nil?
    end
  end

  def data_source?(field, data_source, bo_id)
    return true if data_source.nil?
    return false unless field.lookup_field?
    field_options = field.field_options.with_indifferent_access
    co_id = field_options[:bo_id]
    if co_id.present? && bo_id.present?
      return true if co_id.to_i == bo_id.to_i
    elsif field_options[:data_source].present?
      lookup_id = LookupFields::Constants::DATA_SOURCES_BY_TOKEN[data_source.pluralize.to_sym]
      return true if lookup_id.present? && lookup_id.to_s == field_options[:data_source].to_s
    end
    false
  end

  def non_content_portal_visible_fields
    fields.select { |field| field.custom and !field.deleted and !field.archived? and field.field_options[:displayed_to_requester] == "true".freeze and field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT }
  end

  def non_content_portal_visible_approver_fields
    fields.select { |field| field.custom and !field.deleted and !field.archived? and field.approver_visible? && field.non_content_field? }
  end

  def non_content_visible_fields
    fields.select { |field| field.custom and !field.deleted and !field.archived? and field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT }
  end

  def non_content_fields
    fields.select { |field| field.custom and !field.deleted and field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT }
  end

  # Returns visible fields excluding content fields (static rich text), RTE fields, and attachment fields
  # Useful for subject placeholders and similar contexts where only simple field types are needed
  # Formula fields are included since they can be used in placeholders
  def subject_placeholder_eligible_fields
    fields.select { |field| base_placeholder_eligible_fields?(field) }
  end

  # Returns visible fields including RTE, attachment, and formula fields for document template placeholders
  def document_placeholder_eligible_fields
    non_content_fields
  end

  # Returns visible fields excluding content fields (static rich text), RTE fields, attachment fields, and formula fields
  # Useful for formula placeholders where formula fields cannot reference other formula fields
  def formula_placeholder_eligible_fields
    fields.select { |field| base_placeholder_eligible_fields?(field) && !field.formula_field? }
  end

  # Returns visible fields excluding unsupported field types for custom validation placeholders
  # Excludes: custom_rich_text, custom_static_rich_text, custom_attachment, custom_multi_select_dropdown,
  # custom_multi_lookup, custom_lookup_bigint, custom_paragraph, and formula fields
  def custom_validation_placeholder_eligible_fields
    fields.select { |field| custom_validation_placeholder_eligible_field?(field) }
  end

  # Returns an array of hashes with field name and validation expression placeholders.
  # Used to expose validation expression placeholders in catalog/request_items show API.
  # @param strip [Boolean] when true, strips cf_cd_/cf_/cd_ prefix from placeholder names; when false, appends _#{account_id}
  # @return [Array<Hash>] each entry has :name and :field_options with :validation_expr containing :placeholders
  def validation_expression_placeholders(strip: true)
    flat_fields.each_with_object([]) do |field, result|
      constraint = field.field_options&.dig('validation_constraint')
      next if constraint.blank?

      field_hash = { 'field_options' => { validation_constraint: constraint } }
      placeholders = field.send(:extract_field_names_from_validation_constraint, field_hash)
      placeholders_list = placeholders.map do |formatted|
        if strip
          formatted.sub(/\A(?:cf_cd_|cf_|cd_)/, '')
        else
          "#{formatted}_#{Account.current.id}"
        end
      end.uniq
      result << {
        name: field.name,
        field_options: {
          validation_expr: { placeholders: placeholders_list }
        }
      }
    end
  end

  def requester_fields
    fs_portal_visible_fields
  end

  def approver_fields
    fields.select { |field| field.custom and !field.deleted and !field.archived? and field.approver_visible? }
  end

  def required_requester_fields
    fields.select { |field| field.required && field.portal_field && !field.deleted && !field.archived? }
  end

  def required_fields
    fields.select { |field| field.required && !field.deleted and !field.archived? }
  end

  def mandatory_fields
    User.current.agent? ? required_fields : required_requester_fields
  end

  def multiturn_supported?(channel: :multiturn, workspace_id:, channel_type:)
    !ServiceBot::ComplexForm::CatalogItem.new(channel: channel, item: self, workspace_id: workspace_id, channel_type: channel_type).complex?
  end

  def fetch_fields(req = false)
    formserv_item_fields(req)
  end

  def fetch_fields_api(req = false)
    formserv_item_fields_api(req)
  end

  def formserv_item_fields_api(requester = false)
    requester ? non_content_portal_visible_fields : non_content_visible_fields
  end

  def servicebot_fields
    if User.current.customer?
      fields = requester_can_edit_fields
    else
      fields = fs_visible_fields
    end
    fields.reject { |field| field.field_type.eql?(Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT) }
  end

  def non_date_fields
    ci_fields = []
    fields.each do |field|
      ci_fields << field if field.custom and !field.deleted and !field.archived? and field.field_type != Catalog::ItemConstants::CUSTOM_DATE
      ci_fields.concat(field.fields.select { |f| f.custom and !f.deleted and !f.archived? and f.field_type != Catalog::ItemConstants::CUSTOM_DATE }) if field.has_section?
    end
    ci_fields
  end

  def all_custom_fields
    ci_fields = []
    fields.each do |field|
      ci_fields << field if field.custom and !field.deleted and !field.archived?
      ci_fields.concat(field.fields.select { |f| f.custom and !f.deleted and !f.archived? }) if field.has_section?
    end
    ci_fields
  end

  def date_fields
    flat_fields.select { |field| field if field.field_type == Catalog::ItemConstants::CUSTOM_DATE }
  end

  def lookup_fields
    flat_fields.select { |field| field if field.lookup_field? && !field.archived? }
  end

  def flat_visible_fields
    flat_fields.select { |field| field if !field.deleted and !field.archived? and (field.root_field.blank? || !field.root_field.archived?) }
  end

  def all_lookup_fields
    flat_fields.select { |field| field if (field.lookup_field? || field.multi_lookup_field?) && !field.deleted }
  end

  def flat_dependent_fields
    flat_fields.select { |field| field if field.dependent? && !field.deleted && !field.archived? }
  end

  def multi_select_dropdown_fields
    flat_fields.select { |field| field if field.multi_select_dropdown? && !field.archived? }
  end

  def multi_select_fields_for_api
    flat_fields.each_with_object({}) { |field, hash| hash[field.name] = field if field.multi_select_dropdown? && !field.archived? }
  end

  def multi_lookup_fields
    flat_fields.select { |field| field if field.multi_lookup_field? && !field.archived? }
  end

  def multi_lookup_fields_for_api
    flat_fields.each_with_object({}) { |field, hash| hash[field.name] = field if field.multi_lookup_field? && !field.archived? }
  end

  def multi_select_fields
    flat_fields.select { |field| field if field.multi_select_field? && !field.archived? }
  end

  def all_multi_select_fields
    flat_fields.select { |field| field if field.multi_select_field? }
  end

  def attachment_fields
    flat_fields.select { |field| field if field.attachment_field? }
  end

  # Returns combined names of multiselect, attachment, and formula fields (one iteration).
  def multiselect_attachment_formula_field_names
    flat_fields.select { |field| field if (field.multi_select_field? || field.attachment_field? || field.formula_field?) && !field.archived? }
  end

  # added below function  because multi_select_fields gives duplicate ms fields names if it is added under section
  def existing_multi_select_fields
    flat_fields.each_with_object({}) { |field, hash| hash[field.column_name] = field.id if field.multi_select_field? && !field.column_name.nil? }
  end

  def existing_attachment_fields
    flat_fields.each_with_object({}) { |field, hash| hash[field.column_name] = field.id if field.attachment_field? && !field.column_name.nil? }
  end

  def self.non_date_fields(account,item_ids)
    items = account.catalog_items.active.where(id: item_ids)
    items.each_with_object({}) do |item, hsh|
      hsh["#{item.id}"] = item.non_date_fields
    end
  end

  def self.custom_fields_with_date(account, item_ids)
    items = account.catalog_items.active.where(id: item_ids)
    items.each_with_object({}) do |item, hsh|
      hsh["#{item.id}"] = item.all_custom_fields
    end
  end

  # action should be one of created, updated, deleted
  def push_custom_field_central_changes(field_ids, action)
    field_changes = field_ids.each_with_object([]) do |field_id, field_changes|
      field = find_field_by(:id, field_id)
      next if field.blank?
      field_changes << { name: field.name, type: field.type, label: field.type.eql?(Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]) ? [field.field_options.dig('content_name')] : [field.label] }
    end
    return if field_changes.blank?
    @central_changes = { custom_fields: { action.to_sym => field_changes }}
    push_to_central_v2
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  def trigger_post_addition_callbacks
    Rails.logger.info "Catalog::Item trigger_post_addition_callbacks start a=#{Account.current.id} , item_id=#{id}"
    category_visiblity
    modify_fields_form_id
    modify_look_up_field_mapping(self, LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog])
    clear_picklists_cache
    SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: id, to_db: true, account_id: account_id })
    Rails.logger.info "Catalog::Item trigger_post_addition_callbacks complete a=#{Account.current.id} , item_id=#{id}"
  end

  def trigger_post_modification_callbacks
    Rails.logger.info "Catalog::Item trigger_post_modification_callbacks start a=#{Account.current.id} , item_id=#{id}"
    category_visiblity
    remove_additional_items
    update_group_visibilities if model_changes.key?(:category_id)
    clear_picklists_cache
    hard_delete_fields
    modify_look_up_field_mapping(self, LOOKUP_FIELD_SUPPORTED_MODULES[:service_catalog])
    SidekiqWorker.enqueue(CatalogItemFormserv, { item_id: id, to_db: true, account_id: account_id })
    Rails.logger.info "Catalog::Item trigger_post_modification_callbacks complete a=#{Account.current.id} , item_id=#{id}"
  end

  def bundled_items(options = {})
    return [] unless package?
    customer = options[:user] && options[:user].customer?
    col = "catalog_items.*, " unless customer
    additional_items.visible.active.visible_to_user(options[:user])
      .includes([:icon])
      .select("#{col} catalog_additional_items.mandatory as mandatory")
      .exclude(options[:exclude])
      .search_by_name(options[:search_term])
      .order("catalog_additional_items.position, catalog_additional_items.id")
  end

  def mandatory_additional_item_ids(user = User.current)
    items_scope = additional_items.visible_to_user(user).where("mandatory = 1")
    items_scope = items_scope.accessible_to_client(construct_applicable_to_workspace_id(user.tagged_workspace_id))
    items_scope.ids
  end

  # TODO: move cc methods to account level when deprecating acts_as_api
  def cc_enabled?
    User.current && cc_config.portal_cc_field? && ( !cc_only_company? || User.current.departments.present? )
  end

  def cc_only_company?
    cc_config.company_cc_in_portal?
  end

  def custom_field_as_json_v2(options ={ requester: false, api_v2: true })
    custom_field_as_json options
  end

  def custom_field_as_json_ember(options = { requester: false })
    result = formserv_item_fields(options[:requester]).as_json({
      old_format: true,
      ember: true,
      translate: options[:translate],
      include_formula_metadata: formula_or_attachment_field_supported?,
      include_validation_metadata: custom_validation_enabled?
    })
    # Convert expr from evalserv (#{}) to liquid ({{}}) format for API responses
    convert_expr_to_liquid_in_fields_json(result) if formula_or_attachment_field_supported?
    result
  end

  def fetch_additional_items(usr = current_user,requester = false)
    if package?
      order_by = "catalog_additional_items.position, catalog_additional_items.id".freeze
      if requester
        return additional_items.active.includes({:portal_visible_fields => [:nested_fields ,{:picklist_values => {:sub_picklist_values =>  [:sub_picklist_values]}}]}).visible.visible_to_user(usr,"catalog_items.id, catalog_items.name, catalog_additional_items.mandatory as mandatory, version, service_form_id".freeze).order(order_by)
      else
        return additional_items.active.includes({:visible_fields => [:nested_fields ,{:picklist_values => {:sub_picklist_values =>  [:sub_picklist_values]}}]}).select("catalog_items.id, catalog_items.name, catalog_additional_items.mandatory as mandatory, version, service_form_id".freeze).order(order_by)
      end
    end
    []
  end

  def self.as_blueprint(options)
    Catalog::ItemBlueprint.render_as_json(where(nil), options)
  end

  def loaned_item_locations
    return unless account.ham_enabled? && loaned? && ci_type_id?
    asset_scope(product_id: product_id, ci_type_id: ci_type_id, join_locations: true).select('cmdb_locations.id, cmdb_locations.name').uniq.collect { |location| { id: location.id, name: location.name } }
  end

  def currency_symbol
    Account.current.account_additional_settings.currency_symbol
  end

  def va_complex_form?(channel: :msteams, workspace_id: nil)
    ServiceBot::ComplexForm::CatalogItem.new(channel: channel, item: self, workspace_id: workspace_id).complex?
  end

  def business_rules
    return unless account.business_rules_enabled?
    @business_rules ||= account.business_rules.where(
      module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
      state: BusinessRules::Constants::STATE[:active],
      item_id: id
    )
  end

  def attachment_param_valid?(params: , mobile_request: false)
    !attachment_mandatory || attachment_added_to_sr?(params: params, mobile_request: mobile_request) || business_rules_for_attachment?
  end

  def catalog_item_url
    Rails.application.routes.url_helpers.support_catalog_item_url(display_id, host: account.host, protocol: account.main_url_protocol)
  end

  def diff_transformable?
    true
  end

  def dff_ignorable_columns
    Account.current.catalog_item_icon_sb? ? [] : %w(icon_name)
  end

  def private_item?
    agent_group_visibility == WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level] || group_visibility == Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
  end

  def business_rule_limit
    BaseRedis.get_key(Redis::RedisKeys::BUSINESS_RULES_MAX_SR_LIMIT % { account_id: Account.current.id, item_id: id })
  end

  def set_business_rule_limit
    return if br_limit.blank?
    BaseRedis.set_key(Redis::RedisKeys::BUSINESS_RULES_MAX_SR_LIMIT % {account_id: Account.current.id, item_id: id}, br_limit)
  end

  def remove_client_applicability
    client_applicability.destroy
  end

  def modified_fields=(field_ids)
    @updated_field_ids = field_ids
  end

  def modified_fields
    @updated_field_ids || []
  end

  def custom_fields_modified=(modified = false)
    @custom_fields_changed = modified
  end

  # Only when field label, placeholder modified this been set to true via controller actions.
  def custom_fields_modified?
    @custom_fields_changed || false
  end

  def collect_model_changes_v2
    super
    begin
      @central_changes['custom_fields'] = {}
      @central_changes['custom_fields']['created'], @central_changes['custom_fields']['deleted'] = flat_fields.each_with_object([[], []]) do |fd, (created, deleted)|
        if fd.id.nil?
          created << { name: fd.name, type: fd.type, label: fd.type.eql?(Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]) ? [fd.field_options.dig('content_name')] : [fd.label] }
        elsif fd.deleted.eql?(true)
          deleted << { name: fd.name, type: fd.type, label: fd.type.eql?(Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]) ? [fd.field_options.dig('content_name')] : [fd.label] }
        end
      end
      @central_changes['custom_fields']['updated'] = modified_fields
    rescue RuntimeError => e
      # when catalog item created without fields, formserv won't intialize form. Hence accessing flat_fields will throw exception.
      Rails.logger.info "Formserv message: #{e.message}"
    end
    enrich_template_field_mappings_with_labels
    @central_changes
  end

  def push_field_action_to_central(field, operation)
    push_doc_to_central(field, operation)
    push_choices_to_central(field, operation)
    field.fields.each do |nf|
      push_field_action_to_central(nf, operation)
    end
  end

  def enrich_template_field_mappings_with_labels
    return if @central_changes[:configs].blank?
    return if document_template.blank? || document_template.form.blank?

    # Build a hash of field_name => label from document template form fields
    field_labels_by_name = document_template.form.fields.each_with_object({}) do |field, hash|
      hash[field.name] = field.label
    end

    # Handle configs changes - it can be [old_value, new_value] for updates or just new_value for creates
    configs_change = @central_changes[:configs]

    # Handle arrays (update operations with [old_value, new_value])
    if configs_change.is_a?(Array)
      enriched_configs = configs_change.map do |config_item|
        enrich_template_field_mappings_in_json(config_item, field_labels_by_name)
      end
      @central_changes[:configs] = enriched_configs
      return
    end

    # Handle single value (create operations or string)
    @central_changes[:configs] = enrich_template_field_mappings_in_json(configs_change, field_labels_by_name)
  end

  def enrich_template_field_mappings_in_json(configs_json, field_labels_by_name)
    return configs_json unless configs_json.is_a?(String)

    begin
      configs_hash = JSON.parse(configs_json)
      return configs_json unless configs_hash.is_a?(Hash)
      return configs_json if configs_hash['template_field_mappings'].blank?

      template_field_mappings = configs_hash['template_field_mappings']
      return configs_json unless template_field_mappings.is_a?(Hash)

      # Enrich with labels
      template_field_mappings.each do |field_name, field_config|
        next unless field_config.is_a?(Hash)
        next if field_labels_by_name[field_name].blank?

        field_config['label'] = field_labels_by_name[field_name]
      end

      # Convert back to JSON string
      configs_hash.to_json
    rescue JSON::ParserError
      configs_json
    end
  end

  def translation_scoper
    translations
  end

  def language_mapping_mod_type
    Catalog::ItemConstants::SERVICE_CATALOG
  end

  def stage_names_by_key
    if loaned?
      Catalog::RequestedItem.loaner_requested_item_stage_names_by_key
    elsif document?
      Catalog::RequestedItem.document_requested_item_stage_names_by_key
    else
      Catalog::RequestedItem.requested_item_stage_names_by_key
    end
  end

   # Overriding formserv gem method. Update parent field iff parent_id present
   def update_parent_field(field, new_parent_id)
    if new_parent_id.nil?
      fields << field
    else
      new_parent_field = find_field_by(:id, new_parent_id)
      if new_parent_field.present?
        field.parent_field = new_parent_field
        new_parent_field.fields << field
      else
        fields << field
      end
    end
   end

  def validation_fields?
    flat_fields.any? do |field|
      field.custom && !field.deleted && !field.archived? && field.validation_enabled?
    end
  end

  def validation_fields
    flat_fields.select do |field|
      field.custom && !field.deleted && !field.archived? && field.validation_enabled?
    end
  end

  def clear_pick_list_cache_for_dropdown_fields
    clear_picklists_cache
  end

  # Memoized flat_fields lookups for performance optimization during validation
  # These methods cache flat_fields data to avoid repeated iterations during UPDATE operations

  # Returns a hash of fields indexed by their ID for O(1) lookup
  def flat_fields_by_id
    @flat_fields_by_id ||= flat_fields.index_by(&:id)
  end

  # Returns a Set of valid field names that can be used as formula operands
  # Field names are stripped of account_id suffix to match the format used in formula expressions
  # e.g., "cf_text_field_2_1" becomes "cf_text_field_2"
  # Note: Multi-select fields are supported - their values are converted to comma-separated strings
  def valid_formula_operand_field_names_set
    @valid_formula_operand_field_names_set ||= begin
      flat_fields
        .reject { |field| field.formula_field? || field.content_field? || field.rich_text_field? || field.attachment_field? }
        .map do |field|
          name = strip_account_id_suffix(field.name)
          # For nested fields (level 2 and 3 only, NOT level 1), insert cd_ after cf_ prefix to match placeholder format
          # Level 1 dependent fields have dependent?=true but parent_field=nil, so nested_field?=false
          # Level 2/3 fields have parent_field present, so nested_field?=true
          # Note: cd_ prefix is added in placeholders for ALL nested fields, regardless of whether label starts with digit
          # This matches the logic in render_field_for_formula_placeholder where is_nested=true only for level 2/3
          name = name.start_with?('cf_cd_') ? name : "cf_cd_#{name[3..]}" if field.nested_field? && name.start_with?('cf_')
          name
        end
        .to_set
    end
  end

  def fulfillment_option_configured?
    if Account.current.itam_powered_from_device42?
      device_type_id.present? || physicalsubtype_id.present? || hardware_model_id.present?
    else
      ci_type_id?
    end
  end

  private

  # Returns true if field is eligible for placeholders
  # Filters out: deleted, archived, non-custom, static rich text, RTE, and attachment fields
  def base_placeholder_eligible_fields?(field)
    field.custom && !field.deleted && !field.archived? && field.field_type != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT && !field.rich_text_field? && !field.attachment_field?
  end

  def custom_validation_placeholder_eligible_field?(field)
    return false unless field.custom && !field.deleted && !field.archived?
    return false if field.formula_field?
    return false if Catalog::ItemFormField::UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION.include?(field.field_type)
    true
  end

  def reject_archived_child_fields(visible_fields)
    visible_fields.each do |vf|
      vf.fields&.reject!(&:archived?)
    end
  end

  def format_api_name
    [category.api_name, self.class.api_name_formator(trim_api_name(name, length: 30))].compact.join(API_NAME_MODULE_SEPARATOR)
  end

  def fields_save
    !@field_hard_delete && form_exists? && include_fields
    super
  end

  def field_central_operation(field)
    return :update if deleted
    super
  end

  def attachment_added_to_sr?(params: , mobile_request: )
    attachments = params[:request_item].nil? ? [] : params[:request_item][:attachments]
    mobile_request ? (attachments.length > 0) : (params.dig(:attachments, display_id.to_s) || (params.keys.grep /_file/)).present?
  end

  def business_rules_for_attachment?
    (business_rules || []).any? do |business_rule|
      business_rule.action_data['action'].any? do |action|
        action['name'].include?('attachment_ids')
      end
    end
  end

  def clear_complex_form_cache
    ServiceBot::ComplexForm::CatalogItem.new(item: self, channel: nil).clear_cache
  end

  def custom_field_as_json(options ={ requester: false})
    fetch_fields_method = options[:exclude_content_field] ? :formserv_item_fields_api : :formserv_item_fields
    result = safe_send(fetch_fields_method, options[:requester]).as_json({
      old_format: true,
      requester: options[:requester],
      api_v2: options[:api_v2],
      skip_choices: options[:skip_choices],
      translate: options[:translate],
      include_formula_metadata: options[:include_formula_metadata],
      include_nested_choice_objs: options[:include_nested_choice_objs],
      includes: options[:includes]
    })
    transform_form_field_result_data(result, options: options)
    result
  end

  def transform_form_field_result_data(result, options: {})
    return if result.blank?
    result.each do |field|
      if formula_or_attachment_field_supported?
        convert_field_expr_to_liquid(field)
        process_nested_fields_expr_conversion(field)
      end
      if options[:api_v2] && !Current.private_api?
        opts = field['field_options'] || field[:field_options]
        strip_validation_keys_from_field_options!(opts)
        process_section_fields_validation_keys(field)
      end
    end
  end

  def icon_absolute_path
    icon_name = self[:icon_name] || 'services-default'
    "cdn-ignored/sprites/service-catalog/#{icon_name}.png"
  end

  def reload_item
    self.reload if display_id.nil?
  end

  # if any new catalog_item is added, selected category for the corresponding item will be changed to visible
  def category_visiblity
    if saved_change_to_category_id?
      # previous and present category objects
      category_objects = account.catalog_categories.where(id: saved_changes["category_id"])
      category_objects.each do |category_obj|
        category_visible_items_check(category_obj)
      end
    elsif saved_change_to_visibility? || saved_change_to_deleted? || saved_change_to_group_visibility? || saved_change_to_agent_group_visibility?
      category_visible_items_check
    end
  end

  # To do: need to handle this in formserv gem itself
  def modify_fields_form_id
    flat_fields.each { |f| f.form_id = id }
    save!
  end

  def set_category_gp_visibility(category_obj, group_visible_count)
    return group_visible_count.zero? ? Catalog::Category::REQUESTER_GROUP_VISIBILITY[:restricted] :
               Catalog::Category::REQUESTER_GROUP_VISIBILITY[:visible_to_all]
  end

  def set_category_agent_gp_visibility(category_obj, group_visible_count)
    return group_visible_count.zero? ? Catalog::Category::AGENT_GROUP_VISIBILITY[:restricted] :
               Catalog::Category::AGENT_GROUP_VISIBILITY[:visible_to_all]
  end

  #both visible_count and group_visible count is changed to avoid extra queries. The previous logic is totally changed
  def category_visible_items_check(category_obj = nil)
    category_obj ||= self.category
    return if Thread.current[:sandbox_data_migration] && category_obj.blank?
    visible_items = category_obj.catalog_items.active.published_items.select(ActiveRecord::Base.send(:sanitize_sql_array, ["count(catalog_items.id) visible_count, count(if(catalog_items.group_visibility = ? ,1, NULL)) req_group_visible_count, count(if(catalog_items.agent_group_visibility = ? ,1, NULL)) agent_group_visible_count ", Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters], WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents]])).first
    if visible_items.visible_count.zero?
      visibility_change(category_obj, Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft], visible_items.req_group_visible_count, visible_items.agent_group_visible_count)
    else
      visibility_change(category_obj, Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], visible_items.req_group_visible_count, visible_items.agent_group_visible_count)
    end
  end

  def visibility_change(category_obj, value, req_group_visible_count = 0, agent_group_visible_count = 0)
    if category_obj
      category_obj.visibility = value
      category_obj.group_visibility = set_category_gp_visibility(category_obj, req_group_visible_count)
      category_obj.agent_group_visibility = set_category_agent_gp_visibility(category_obj, agent_group_visible_count)
      category_obj.save
    end
  end

  def remove_additional_items
    if (saved_change_to_deleted? && deleted?) || (saved_change_to_visibility? && visibility == Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft])

      item_mappings.delete_all if deleted? && package?
      destroy_parent_item_mappings
    end
  end

  def destroy_parent_item_mappings
    Catalog::AdditionalItem.includes(:item).where({account_id: self.account_id, additional_item_id: self.id}).each do |additional_item|
      additional_item.save_item = true
      additional_item.destroy
    end
  end

  def asset_availability
    return unless (visibility == Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]) && loaned? && fulfillment_option_configured? && !deleted? && account.ham_enabled?

    if Account.current.itam_powered_from_device42?
      loaner_asset_available = Itam::Services::Cmdb::DevicesReader.new.list(build_list_loaner_device_args(self), [:device_id]).present?
    else
      loaner_asset_available = asset_scope(product_id: product_id, ci_type_id: ci_type_id).first.present?
    end
    ci_availability_error unless loaner_asset_available
  end

  def ci_availability_error
    err_msg = ''
    if Account.current.itam_powered_from_device42?
      err_msg = I18n.t('catalog.item.ci_not_available')
    else
      if product_id?
        err_msg = I18n.t('catalog.item.product_not_available', name: product.name)
      else
        err_msg = I18n.t('catalog.item.asset_not_available', name: ci_type.label)
      end
    end
    errors.add(:base, err_msg)
  end

  def check_type_conversion
    if item_type_changed? && loaned?
      if as_additional_item_mappings.first
        errors.add(:base, I18n.t("catalog.item.child_item_in_bundle"))
        throw(:abort)
      end
    end
  end

  def update_group_visibilities
    self.group_visibilities.update_all("category_id = #{self.category_id}")
  end

  def destroy_group_visibilities
    group_visibilities.delete_all
  end

  def check_and_update_indices
    return unless model_changes.include?(:name)
    scheduled_set = Sidekiq::ScheduledSet.new
    old_job = scheduled_set.detect { |ss|  ss["args"][0]["item_id"] == id }
    if old_job
      old_job.delete
    else
      args = {id: id , partition: KairosWrapper::LOW_RPM, webhook_params: {account_id: account.id , to_invoke: 'requested_items_es_update'}}
      KairosWrapper.deque_job(args.deep_symbolize_keys)
    end
    args[:method] = 'enque_job'
    args[:scheduled_time] = (Time.now + 5.minutes).iso8601
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
  end

  def hard_delete_fields
    SidekiqWorker.enqueue(NullifyCustomFields::CatalogFormservDelete, { item_id: id }) if deleted_fields.any?
  end

  def cc_config
    @cc_config ||= account.ticket_fields_from_cache.detect { |field| field.field_type.eql?("default_requester".freeze) }
  end

  def managed_application
    return if product_id.nil?
    errors.add(:base, 'Application Not Found') and return unless application
    errors.add(:base, 'Not a managed Application') unless application.managed?
  end

  def inline_credentials?(config)
    return false unless Account.current.api_requested_for_lookup?
    config.dig('api_config', 'credential_id').eql?(Itil::CredentialsConstants::INLINE_CREDENTIAL) && Itil::CredentialsConstants::REQUESTED_FOR_INLINE_AUTH.include?(config.dig('api_config', 'authentication', 'auth_type'))
  end

  def can_populate_configuration?
    # Field and item configuration will be populated from populate_field_api_name method during create
    (transaction_include_any_action?([:create]) ? false : true) && super
  end

  def config_module_type
    :CatalogItemConfiguration
  end

  def config_field_module_type
    :CatalogItemFormFieldConfiguration
  end

  def populate_field_configurations
    is_soft_deleted = previous_changes.key?(:deleted) && deleted?
    if is_soft_deleted
      remove_field_configurations
      return
    end

    deleted_fields = flat_fields.select(&:deleted?)
    field_model_class = Object.const_get(self.class.const_get('FIELD_CLASS'))
    field_model_class.bulk_handle_configuration(deleted_fields, flat_fields - deleted_fields, config_field_module_type)
  end

  def remove_field_configurations
    is_soft_deleted = previous_changes.key?(:deleted) && deleted?
    if is_soft_deleted && previous_changes.key?(:api_name)
      item_api_name = previous_changes[:api_name][0]
    else
      item_api_name = api_name
    end
    InstanceManagement::InstanceConfiguration.remove_child_field_configurations(item_api_name,
      workspace.try(:api_name),
      config_module_type,
      config_field_module_type)
  end

  # During create request _parent_form api_name is nil hence this method is to set api name for fields and populate configuration
  def populate_field_api_name
    flat_fields.each do |field|
      field.safe_send(:set_im_api_name)
      field.safe_send(:set_field_choices_api_name)
    end
    # After the create event @central_changes persist the model changes. Tt has the same old model changes used for create.
    # If we dont clear it, update payload via populate_field_api_name, will also have the same create model changes
    @central_changes = {}
    save
  end

  def update_association_es?
    Ticket::Search::CatalogItem.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= Ticket::Search::CatalogItem.fetch_custom_write_params(self)
  end

  def clear_picklists_cache
    drop_fields = flat_fields.select { |field| Itil::ItilValidationHelper::DROP_FIELDS.include?(field.field_type) }
    drop_fields.each { |field| field.clear_catalog_picklist_value_from_cache }
  end

  def should_hypertrail_consume?(action, model_changes)
    return false if action == :update && model_changes.blank?
    true
  end

  def outdate_translations?
    keys_to_be_nullified.any? || custom_fields_modified?
  end

  def keys_to_be_nullified
    (model_changes.keys & [:name, :short_description, :description])
  end
end
