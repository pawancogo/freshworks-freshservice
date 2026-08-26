require 'ancestry'
class Catalog::Category < ApplicationRecord

  include Itil::SaveModelChanges
  include FsRabbitMq::Publisher
  include ::UtilityConcerns::CentralService
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include MultiLingual::OutdateTranslations
  include ::CatalogConcerns::CategoryHierarchicalInfo
  include ::CatalogConcerns::Category
  include Cache::Memcache::Catalog::Category
  include Helpdesk::CatalogUtility
  include Portal::WorkspaceScope

  self.table_name = "catalog_categories"

  alias_attribute :title, :name

	belongs_to_account

  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :catalog_categories
  # removed dependent nullify because it is not pushing pay load during category null update & causing analytics inaccuracy
  has_many :catalog_items, class_name: "Catalog::Item"
  has_many :visibile_active_catalog_items, -> { where(deleted: false, visibility:
    Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s) }, class_name: "Catalog::Item"
  has_one :category_hierarchy, class_name: "Catalog::CategoryHierarchy", dependent: :destroy
  has_ancestry(cache_depth: true)
  acts_as_list scope: :account_id

  handle_record_not_unique(index: 'index_catalog_categories_on_acc_ws_name', message: { name: :'has already been taken' })

	xss_sanitize  :only => [:name, :description], :plain_sanitizer => [:name, :description]

  central_publishable central_target: :catalog_category, blueprint: Catalog::CategoryBlueprint

  validates :name, presence: true, length: { maximum: 255 }

  validate :validate_ancestry_depth, on: [:create, :update], if: -> { Account.current.itsm_category_hierarchy? }
  validate :validate_category_limit, on: :create, if: -> { Account.current.itsm_category_hierarchy? }
  validate :validate_subcategory_limit, on: :create, if: -> { Account.current.itsm_category_hierarchy? }

  handle_sandbox_operation

  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.safe_send(:format_api_name)) }
  # prepend it. else dependent: nullify takes precedence and this does not work
  # https://github.com/rails/rails/issues/3458
  before_destroy :check_if_item_exists, prepend: true
  before_destroy :update_parent_hierarchy_on_destroy, if: -> { Account.current.itsm_category_hierarchy? }

  after_commit :nullify_dependent, on: :destroy
  after_save :update_hierarchical_info, if: -> { Account.current.itsm_category_hierarchy? && require_update? }
  after_commit :clear_catalog_hierarchy_cache, if: -> { Account.current.itsm_category_hierarchy? && !require_update? }
  clear_stale_translations

  alias_method :im_parent, :parent

  CATEGORY_SORT_ORDER = { az: 'az', custom: 'custom' }.freeze

  CATEGORY_HIERARCHY_MAX_LEVEL = 3
  CATEGORY_HIERARCHY_PAGINATION_LIMIT = 30
  CATEGORY_HIERARCHY_PAGINATION_OFFSET = 0
  CATEGORY_MOVE_LIMIT = 500

  # ((<agent workspace visibility check>) or (<agent groups visibility check>) or (<all agents visibility check>))
  AGENT_VIS_QUERY_STR_WITH_WS = <<~SQL.squish
    (
      (
        catalog_group_visibilities.group_type = ? AND
        catalog_group_visibilities.group_id IN (?)
      ) OR
      (
        catalog_group_visibilities.group_type = ? AND
        catalog_group_visibilities.group_id IN (?)
      ) OR
      catalog_categories.agent_group_visibility = ?
    )
  SQL

  # ESM:Cleanup
  # ((<agent groups visibility check>) or (<all agents visibility check>))
  AGENT_VIS_QUERY_STR_WITHOUT_WS = <<~SQL.squish
    (
      (
        catalog_group_visibilities.group_type = ? AND
        catalog_group_visibilities.group_id IN (?)
      ) OR
      catalog_categories.agent_group_visibility = ?
    )
  SQL

  # ((<requester groups visibility check>) or (<all requesters visibility check>))
  REQ_CAT_VIS_QUERY_STR = <<~SQL.squish
    (
      (
        catalog_group_visibilities.group_type = ? AND
        catalog_group_visibilities.group_id IN (?)
      ) OR
      catalog_categories.group_visibility = ?
    )
  SQL

  scope :visible_categories, -> (user) do
    return if user.agent? && user.admin_tasks
    query = select("DISTINCT(catalog_categories.id), catalog_categories.*")
      .joins("LEFT OUTER JOIN catalog_group_visibilities ON catalog_categories.id = catalog_group_visibilities.category_id AND catalog_categories.account_id = catalog_group_visibilities.account_id")

    if user.agent?
      query.where(Catalog::UserVisibilityHelper.category_agent_vis_query(user))
    else
      query.where(Catalog::UserVisibilityHelper.category_requester_vis_query(user))
    end
  end

  strategic_scope :visible
  scope :visible_itsm, -> {
    query = where(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      .joins(:workspace)
      .where('workspaces.state != ?', Workspace::WORKSPACE_STATE[:archived])
    query.where('catalog_categories.workspace_id IN (?)', Workspace.fetch_accessible_workspace_ids)
  }
  scope :visible_msp, -> {
    query = where(visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
      .joins(:workspace)
      .where('workspaces.state != ?', Workspace::WORKSPACE_STATE[:archived])
    query.where('catalog_categories.workspace_id = ?', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  }

  strategic_scope :all_accessible_categories
  scope :all_accessible_categories_itsm, -> {
    workspace_visible.where('catalog_categories.workspace_id IN (?)', Workspace.fetch_accessible_workspace_ids)
  }
  scope :all_accessible_categories_msp, -> {
    where('catalog_categories.workspace_id = ?', Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  }

  scope :workspace_visible, -> {
      joins(:workspace).where('workspaces.state != ?', Workspace::WORKSPACE_STATE[:archived])
  }

  scope :restrict_loaner_and_bundle, -> do
    joins('JOIN catalog_items ON catalog_categories.id = catalog_items.category_id AND catalog_categories.account_id = catalog_items.account_id')
    .where(['catalog_items.item_type IN (?) AND catalog_items.visibility = ? AND (catalog_items.package = 0 OR catalog_items.package IS NULL) AND catalog_items.deleted = 0',
      Catalog::ItemConstants::NON_LOANER_TYPES, Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]]).distinct
  end

  scope :restrict_create_child, -> do
    joins('JOIN catalog_items ON catalog_categories.id = catalog_items.category_id AND catalog_categories.account_id = catalog_items.account_id')
    .where(['catalog_items.visibility = ? AND (catalog_items.create_child = 0 OR catalog_items.create_child IS NULL) AND catalog_items.deleted = 0', Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]]).distinct
  end

  scope :restrict_bundle, -> do
    joins('JOIN catalog_items ON catalog_categories.id = catalog_items.category_id AND catalog_categories.account_id = catalog_items.account_id')
    .where(['catalog_items.visibility = ? AND (catalog_items.package = 0 OR catalog_items.package IS NULL) AND catalog_items.deleted = 0', Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]]).distinct
  end

  strategic_scope :client_applicable
  scope :client_applicable_msp, -> (workspace_id, visibility = nil) {
    visibility ||= Array(Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    base_query = joins('JOIN catalog_items as ci ON catalog_categories.account_id = ci.account_id AND catalog_categories.id = ci.category_id')
      .joins('LEFT OUTER JOIN helpdesk_accesses as ha ON ha.accessible_type = "Catalog::Item" AND ha.accessible_id = ci.id')
    if workspace_id.include?(-1)
      base_query.where('ha.id is null').distinct
    elsif workspace_id == [0]
      base_query.none
    else
      base_query.joins('LEFT OUTER JOIN workspace_accesses as wa ON wa.account_id = ha.account_id AND wa.access_id = ha.id')
        .where(['ha.access_type = ? AND ci.visibility in (?) AND ci.deleted = 0 AND (wa.workspace_id in (?) OR wa.workspace_id = ?)', Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:workspaces], visibility, workspace_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]).distinct
    end
  }

  scope :ordered, -> {
    order(Arel.sql('catalog_categories.position ASC'))
  }

  scope :with_workspace_restriction, -> {
      select('catalog_categories.*, workspaces.restricted AS workspace_restricted, workspaces.state AS workspace_state')
  }

  scope :category_count, -> {
    where('catalog_categories.global_position = 0')
       .select('catalog_categories.id')
  }

  scope :sorted_by_order, ->(sort_order) {
    if sort_order == CATEGORY_SORT_ORDER[:az]
      reorder(Arel.sql("catalog_categories.name COLLATE utf8mb4_general_ci"))
    else
      reorder(Arel.sql('global_position = 0, global_position ASC, CASE WHEN global_position = 0 THEN catalog_categories.created_at ELSE NULL END'))
    end
  }

  scope :categories_at_depth_level, ->(level) { where(ancestry_depth: level).includes(:category_hierarchy) }

  REQUESTER_GROUP_VISIBILITY = {visible_to_all: 1, restricted: 2}

  AGENT_GROUP_VISIBILITY = {visible_to_all: 1, restricted: 2}

	def category_icon_attributes=(attributes)
		return build_icon(attributes) if icon.nil?
		icon.update(attributes)
	end

	def is_hardware?
		self.ref_id == Catalog::ItemConstants::DEFAULT_CATEGORY[:hardware]
	end

	def is_software?
		self.ref_id == Catalog::ItemConstants::DEFAULT_CATEGORY[:software]
	end

	def is_default?
		self.ref_id.present?
	end

	#Fetching catalog items(id,name) as single MySQL object,instead of individual Active Record object.
  def self.get_catalog_categories(account)
    ActiveRecord::Base.execute("select id,name from catalog_categories where account_id = ? and workspace_id = ? and visibility = ? order by name",
      account.id, Workspace.current.display_id, Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published].to_s )
  end

  def self.preload_category_translations(categories)
    return {} unless MultiLingual::TranslationService.should_translate?
    categories.map(&:workspace_id).uniq.index_with { |workspace_id| Catalog::MultiLingual::CategoryTranslation.new(workspace_id) }
  end

  def ci_type_ref_id
    case self.ref_id
    when Catalog::ItemConstants::DEFAULT_CATEGORY[:hardware]
      Cmdb::CmdbConstants::CI_TYPES[:hardware]
    when Catalog::ItemConstants::DEFAULT_CATEGORY[:software]
      Cmdb::CmdbConstants::CI_TYPES[:software]
    end
  end

  def as_json(options = {})
    options[:except] = [:account_id, :ancestry, :ancestry_depth, :ref_id]
    json_hash = super options
    json_hash["category"]
  end

  def self.as_blueprint(options)
    Catalog::CategoryBlueprint.render_as_json(where(nil), options)
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def trigger_sb_callbacks
    Rails.logger.info "Catalog::Category trigger sandbox callbacks a=#{Account.current.id} , category_id=#{id}"
    push_to_central_v2
  end

  def translated_name(category_context: nil)
    return name unless ::MultiLingual::TranslationService.should_translate?
    (category_context || translation_context).translate(category_name: name) || name
  end

  def translation_scoper
    workspace.translations.where(entity_type: self.class.name)
  end

  def language_mapping_mod_type
    Catalog::ItemConstants::SERVICE_CATALOG
  end

  def fetch_hierarchy_info(opts)
    return unless Account.current&.itsm_category_hierarchy?
    opts.dig(:hierarchy_info_cache, id, :hierarchical_info)
  end

  # override below function from gem because when we use .parent, it wouldn't append account_id with that query
  # sql without account may lead to memory leak.
  # sample query for category.parent before : SELECT `catalog_categories`.* FROM `catalog_categories` WHERE `catalog_categories`.`id` = 12 LIMIT 1
  def parent
    return nil if ancestry.blank?
    # ancestry = "5/89", then parent is 89
    parent_id = ancestry.split("/").last
    self.class.where(
      id: parent_id,
      account_id: Account.current.id
    ).first
  end

  def collect_properties_v2(options = {})
    params = super(options)
    return params unless Account.current.itsm_category_hierarchy? && model_changes.key?(:ancestry)

    ancestry_obj = model_changes[:ancestry]
    prev_id = extract_parent_id(ancestry_obj.first)
    new_id  = extract_parent_id(ancestry_obj.last)
    names = category_prev_and_new_names(prev_id, new_id)
    prev_parent_name = names[prev_id]
    new_parent_name  = names[new_id]
    params[:central_changes][:model_changes][:parent_names] = [prev_parent_name, new_parent_name]
    params
  end

	private

  def require_update?
    ((model_changes.keys & [:ancestry, :ancestry_depth]).any? || category_hierarchy.nil?)
  end

  # category will not be deleted if it has non deleted items
  def check_if_item_exists
    if self.catalog_items.active.present?
      self.errors.add(self.name, I18n.t('catalog.category.category_cant_deletion_messge'))
      throw(:abort)
    end
  end

  def nullify_dependent
    catalog_items.update_all_in_batches({ category_id: nil }, nil, { exec_method_name: { push_to_central_v2: nil }, exec_method_class: Catalog::Item})
  end

  # Skipping requester group visiblity changes for catalog category.
  def push_to_central_v2?
    central_v2_operation.eql?(:destroy) || (model_changes.keys & [:name, :visibility, :description]).any?
  end

  def config_module_type
    :CatalogCategoryConfiguration
  end

  def format_api_name
    trim_api_name(name, length: 30)
  end

  def outdate_translations?
    keys_to_be_nullified.any?
  end

  def translation_context
    @translation_context ||= Catalog::MultiLingual::CategoryTranslation.new(workspace_id)
  end

  def keys_to_be_nullified
    (model_changes.keys & [:name])
  end

  def extract_parent_id(ancestry_value)
    return nil if ancestry_value.nil?
    last_segment = ancestry_value.to_s.split("/").last
    last_segment&.to_i
  end

  def category_prev_and_new_names(prev_id, new_id)
    self.class.where(id: [prev_id, new_id].compact).pluck(:id, :name).to_h
  end

    def validate_category_limit
      current_count = workspace.global_catalog_categories.count
      return unless current_count >= 1000
      errors.add(:base, I18n.t('catalog.category.max_overall_count', max_count: 1000))
    end

    def validate_subcategory_limit
      return if ancestry.blank? # Skip for root level categories (they have no ancestry)

      # Get the parent category from ancestry
      parent_category = parent
      return unless parent_category

      # Count current children of the parent
      current_subcategory_count = parent_category.children.count
      return unless current_subcategory_count >= 250
      errors.add(:base, I18n.t('catalog.category.max_subcategory_count', max_count: 250))
    end
end
