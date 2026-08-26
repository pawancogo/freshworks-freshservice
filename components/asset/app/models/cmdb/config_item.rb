class Cmdb::ConfigItem < ApplicationRecord

  include Itil::ModelMethods
  include Asset::CiLevelFields
  include Search::ElasticSearchIndex
  include Workflow::Inherits::HasWorkflow
  include AssetWorkflowUtil
  include ::SearchConcerns::EsIndex
  include UseIndex
  include Asset::CiElasticSearchMethods
  include Asset::AssetSourceConcern
  include Itil::SaveModelChanges
  include Cmdb::CmdbHelper
  include Asset::AliasNameHandler
  include Cmdb::CmdbConstants
  include Contract::ContractConstants
  include Cmdb::Client::SerialNumberHandler
  include Asset::Cache::CiType
  include Asset::CiTypeToAssetType
  include FsRabbitMq::Publisher
  include DateTimeFormatter
  include Marketplace::DataApiConcern
  include Cmdb::AssetScope
  include ::UtilityConcerns::CentralService
  include Enrichment::Constant
  include RedisDisplayId::Enabler
  include Asset::ProcessSave
  include Asset::AssociationHelper
  include Redis::OthersRedis
  include Asset::DuplicateProcessHandler

  include ::InfraConcerns::BigBrother
  include LookupFields::ActsAs::Datasource
  include Asset::AssetLookupFieldMethods
  include Freshrelease::FreshreleaseUtil
  include ::InstanceManagementConcerns::SandboxConcern
  include Workspace::NonArchivedScope
  include ::Asset::Service
  include Search::Association::Index
  include Asset::ActivityActorConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::SearchConcerns::Esv2CentralSync
  include Asset::AssociatedObjectsConcern
  include InstanceConfiguration::Publisher
  include ::Itil::CustomReports::Common::CmdbCustomReports

	self.table_name = "cmdb_config_items"
  self.primary_key = :id

  concerned_with :central_v2_methods
  include ::Cmdb::ConfigItem::CentralV2Methods

  enable_redis_display_id key_proc: Proc.new {
    "#{$redis_namespace}:#{Redis::RedisKeys.key(:asset_display_id, Account.current.id)}"
  }

	xss_sanitize  only: [:name, :description, :asset_tag], plain_sanitizer: [:name, :asset_tag], html_sanitize: [:description]
	attr_accessor :assigned_on_date, :assigned_on_time, :level_field_attributes, :highlight_name, :highlight_description, :skip_ec2_ebs_rds_uniqueness,
                :is_from_import, :has_discovery_agent, :from_discovery, :from_workspace_archival, :from_po, :from_cloud_discovery, :from_mkp_discovery,
                :from_services, :from_potential_services, :managed_ci_operation, :had_managed_source, :skip_mandatory_check, :skip_default_unique_check,
                :source_account_id, :mkp_app_ids, :is_identifier_hash_updated, :populate_config

  attr_accessor *Cmdb::AssetAssociationData::FIELD_TYPE_TO_REFERENCED_TABLE_MAPPING.keys

  alias_attribute :from_health_updater, :from_potential_services
  alias_attribute :discovery_enabled, :is_discovery_enabled
  alias_attribute :asset_type_id, :ci_type_id
  alias_attribute :configuration_label, :name
  belongs_to_account
	
  belongs_to :ci_type, class_name: "Cmdb::CiType"
	belongs_to :department, class_name: "Itil::Department"
	belongs_to :user, class_name: "User"
	belongs_to :author, polymorphic: true
  belongs_to :agent, -> { where('users.helpdesk_agent = true') }, class_name: "User"
  belongs_to :itil_subscription, class_name: "Itil::ItilSubscription", foreign_key: :account_id, 
    primary_key: :account_id#, counter_cache: :total_assets
  belongs_to :location, class_name: "Cmdb::Location"
  belongs_to :depreciation, class_name: "Cmdb::Finance::Depreciation"
  belongs_to :group, :class_name => 'Group'
  belongs_to :workspace, primary_key: 'display_id', class_name: 'Workspace'

  has_one :cmdb_ci_level_0_field, class_name: 'Cmdb::CiLevel_0Field',dependent: :destroy
  has_one :cmdb_ci_level_1_field, class_name: 'Cmdb::CiLevel_1Field',dependent: :destroy
  has_one :cmdb_ci_level_2_field, class_name: 'Cmdb::CiLevel_2Field',dependent: :destroy
  has_one :cmdb_ci_level_3_field, class_name: 'Cmdb::CiLevel_3Field',dependent: :destroy
  has_one :cmdb_ci_level_4_field, class_name: 'Cmdb::CiLevel_4Field',dependent: :destroy
  has_one :cmdb_software, class_name: "Cmdb::Software",dependent: :destroy
  has_many :application_installations, class_name: "Cmdb::ApplicationInstallation", dependent: :destroy
  has_many :source_mappings, -> { where(item_type: Cmdb::SourceMapping::ITEM_TYPES[:config_item]) }, class_name: "Cmdb::SourceMapping", dependent: :destroy, foreign_key: :item_id
  has_many :sources, through: :source_mappings, source: :config_item_source
  has_one :scan_agent, class_name: "Itil::ScanAgent"
  has_many :cmdb_expenses, -> { where(item_type: Cmdb::Expense::ITEM_TYPES[:cmdb_config_item]) }, class_name: "Cmdb::Expense", dependent: :delete_all, foreign_key: :item_id
  has_many :cmdb_components, class_name: "Cmdb::Component", dependent: :delete_all
  has_one :cmdb_virtual_machine, class_name: "Cmdb::VirtualMachine", dependent: :destroy

  has_many :ci_relationships, -> { order(:relationship_id) }, as: :primary, 
    class_name: "Cmdb::CiRelationship", dependent: :destroy
  has_many :reverse_ci_relationships, as: :secondary, class_name: "Cmdb::CiRelationship", dependent: :destroy
  # has_many :related_config_items, class_name: "Cmdb::ConfigItem", through: :ci_relationships, source: :secondary_ci , include: :ci_type

  has_many :cmdb_requests, -> { where(item_type: Cmdb::Request::ITEM_TYPE[:cmdb_config_item]) }, class_name: "Cmdb::Request", foreign_key: :item_id, dependent: :destroy
  has_many :asset_requests, -> { where(item_type: [Cmdb::Request::ITEM_TYPE[:cmdb_config_item], Cmdb::Request::ITEM_TYPE[:cmdb_service]]) }, class_name: "Cmdb::Request", foreign_key: :item_id, inverse_of: :item
  has_many :contract_items, class_name: "Cmdb::ContractItem", foreign_key: :item_id, dependent: :destroy
  has_many :problems, class_name: "Itil::Problem", through: :cmdb_requests, source: :requestable, source_type: "Itil::Problem"
  has_many :tickets, class_name: "Helpdesk::Ticket", through: :cmdb_requests, source: :requestable, source_type: "Helpdesk::Ticket"
  has_many :archive_tickets, class_name: "Helpdesk::ArchivedDB::Ticket", through: :cmdb_requests, source: :requestable, source_type: "Helpdesk::ArchivedDB::Ticket"
  has_many :itil_changes, class_name: "Itil::Change", through: :cmdb_requests, source: :requestable, source_type: "Itil::Change"
  has_many :releases, class_name: "Itil::Release", through: :cmdb_requests, source: :requestable, source_type: "Itil::Release"
  has_many :activities, class_name: 'Helpdesk::Activity', as: 'notable', dependent: :nullify
  has_many :asset_candidates, class_name: "Cmdb::AssetCandidate", dependent: :destroy, foreign_key: :asset_id
  has_many :user_assignment_histories, class_name: 'Cmdb::AssetAssignmentHistory', foreign_key: :asset_id, dependent: :destroy
  has_many :migrated_assignment_activities, class_name: 'Cmdb::AssetAssignmentActivity', foreign_key: :asset_id, dependent: :destroy
  
  has_many_attachments
  has_many_cloud_files

  has_many :purchase_order_association, -> { where(module_id: Pom::PurchaseOrderAssociation::MODULE_TYPES[:asset]) }, class_name: "Pom::PurchaseOrderAssociation", foreign_key: :item_id, dependent: :destroy
  has_many :purchase_orders, class_name: 'Pom::PurchaseOrder', through: :purchase_order_association
  before_validation :set_roots_ref_id, :set_alias_name, :reset_depreciation
  before_validation :parse_assignment_date, :if => :assigned_on_date
  before_validation :assign_primary_workspace, on: :create
  before_validation :set_previous_sources

  validate :asset_workspace_state, on: [:update], if: -> { from_discovery || from_cloud_discovery }
  validate :serial_number_occupied?, if: :hardware?
  validate :installed_machine_validation, if: :software?
  validate :ec2_ebs_rds_uniqueness, unless: :skip_ec2_ebs_rds_uniqueness
  validate :set_disabled_attr, on: :create
  validate :department_used_by, on: [:create, :update]
  validate :default_fields_uniqueness, unless: -> { from_po || from_discovery || from_cloud_discovery || restore? || moved_to_trash? || skip_default_unique_check }
  validate :check_for_mandatory_field, unless: -> { from_po || from_discovery || from_cloud_discovery || restore? || moved_to_trash? || permanent_delete? || skip_mandatory_check }
  validate :check_enable_ci?, on: :update, if: -> { restore? || discovery_enabled? }
  validate :discard_duplicate_process, on: [:update, :destroy]
  validate :assigning_deactivated_user?, if: -> { User.current }
  validate :check_for_boundary_date_values, on: [:create, :update]
  validate :invalid_workspace?, on: [:create, :update]

  # validates_associated :cmdb_ci_level_0_field, :message => "Validation Failed"

  scope :visible, -> { where(deleted: false) }
  scope :active, -> { where(deleted: false, disabled: false) }
  scope :inactive, -> { 
    where(["(cmdb_config_items.deleted = ? or cmdb_config_items.disabled = ?) and cmdb_config_items.trashed = ? ", 
      true, true, false]) 
  }
  scope :filter_by_ci_type, lambda {|ci_type| 
    where(["cmdb_config_items.roots_ref_id = ?",CI_TYPES[ci_type.downcase.to_sym]])
  }
  scope :loaner, -> { where(usage_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]) }
  scope :permanent, -> { where(usage_type: Catalog::ItemConstants::ITEM_TYPE[:permanent]) }
  
  scope :of_project, lambda { |project_id| 
    joins("INNER JOIN cmdb_requests ON cmdb_requests.item_id = cmdb_config_items.id AND
      cmdb_requests.account_id = cmdb_config_items.account_id")
    .where("cmdb_requests.requestable_type = 'Project' and cmdb_requests.requestable_id = ?",project_id)
  }

  scope :search_active_assets_by_asset_tag, lambda { |query| where(["cmdb_config_items.asset_tag LIKE ?", "#{query}%"]).active }

  scope :search_active_assets_by_serial_number, lambda { |query|
    joins("INNER JOIN cmdb_ci_level_0_fields 
      ON cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id 
      AND cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id").
    active.
    where(sanitize_sql_array(["cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.serial_number_field} LIKE ?", "#{query}%"])).
    where(["cmdb_config_items.roots_ref_id = ?",Cmdb::CmdbConstants::CI_TYPES[:hardware]])
  }

  scope :search_assets_by_serial_number, lambda { |query|
    joins('INNER JOIN cmdb_ci_level_0_fields
      ON cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id
      AND cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id').
    where(sanitize_sql_array(["cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.serial_number_field} LIKE ?", "#{query}%"])).
    where(['cmdb_config_items.roots_ref_id = ?', Cmdb::CmdbConstants::CI_TYPES[:hardware]])
  }

  scope :search_active_assets_by_name, lambda { |query| where(["cmdb_config_items.name LIKE ?", "#{query}%"]).active }

  scope :search_active_assets_by_name_tag_serial_number, lambda { |query|
    joins(sanitize_sql_array(["LEFT JOIN cmdb_ci_level_0_fields
      ON cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id
      AND cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id
      AND cmdb_config_items.roots_ref_id = ?", Cmdb::CmdbConstants::CI_TYPES[:hardware]])).
    active.
    where(sanitize_sql_array(["(cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.serial_number_field} like :search_term AND cmdb_config_items.roots_ref_id = :ref_id) OR cmdb_config_items.asset_tag like :search_term OR cmdb_config_items.name like :search_term", search_term: "%#{query[:search_term]}%", ref_id: Cmdb::CmdbConstants::CI_TYPES[:hardware]])).
    preload(query[:associations]).order("#{query[:order_by]}": :"#{query[:order_dir]}")
  }

  scope :fulfill_request_items, -> (ci_type, product_id = nil) do
    conditions = ActiveRecord::Base.send(:sanitize_sql_array, [' cmdb_config_items.ci_type_id in (?) ', ci_type.visible_subtree_ids])
    if ci_type.is_consumable?
      conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.quantity_field.to_s} > 0 "])
    else
      conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.asset_state_field.to_s} = ? ", Cmdb::CmdbHelper::IN_STOCK])
    end
    conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.product_field} = ? ", product_id]) if product_id
    select('cmdb_config_items.id, cmdb_config_items.display_id, cmdb_config_items.name, cmdb_config_items.asset_tag, cmdb_config_items.department_id, cmdb_config_items.location_id, cmdb_config_items.roots_ref_id, cmdb_config_items.agent_id, cmdb_config_items.impact, cmdb_config_items.created_at, cmdb_config_items.updated_at')
    .joins('INNER JOIN cmdb_ci_level_0_fields on cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id and cmdb_config_items.id = cmdb_ci_level_0_fields.config_item_id')
    .where(conditions)
    .preload(:department, :location).order('cmdb_config_items.created_at')
  end

  scope :fetch_assets, -> (usage_type, ci_type = nil, requester_id = nil) do
    conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.usage_type in (?)", usage_type])
    conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_config_items.user_id = (?)", requester_id]) if requester_id
    conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_config_items.ci_type_id in (?)", ci_type.visible_subtree_ids]) if ci_type
    select('cmdb_config_items.id, cmdb_config_items.display_id, cmdb_config_items.name, cmdb_config_items.ci_type_id, asset_tag, location_id, cmdb_config_items.roots_ref_id, cmdb_config_items.user_id, cmdb_config_items.agent_id, cmdb_config_items.impact, cmdb_config_items.created_at, cmdb_config_items.updated_at, cmdb_config_items.department_id')
    .where(conditions)
    .preload(:location, :user).order('cmdb_config_items.created_at')
  end

  scope :loaner_assets, -> (ci_type_id, product_id, location_id = nil, search_term = nil) do
    conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.usage_type in (?)", Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY.key('loaner')])
    if product_id
      conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.product_field} = (?)", product_id])
    else
      conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_config_items.ci_type_id = (?)", ci_type_id]) if ci_type_id
    end
    conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_config_items.location_id = (?)", location_id ]) if location_id
    conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.asset_state_field.to_s} in (?)", [Cmdb::CmdbHelper::IN_STOCK, Cmdb::CmdbHelper::IN_USE]])
    conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" and cmdb_config_items.name like (?)", search_term + '%']) if search_term
    select('cmdb_config_items.id, cmdb_config_items.display_id, cmdb_config_items.name, cmdb_config_items.ci_type_id, cmdb_config_items.department_id, asset_tag, location_id, cmdb_config_items.roots_ref_id, cmdb_config_items.user_id, cmdb_config_items.agent_id, cmdb_config_items.impact, cmdb_config_items.created_at, cmdb_config_items.updated_at')
    .joins('INNER JOIN cmdb_ci_level_0_fields on cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id and cmdb_config_items.id = cmdb_ci_level_0_fields.config_item_id')
    .where(conditions)
    .preload(:location, :user).order('cmdb_config_items.created_at')
  end

  scope :exclude_assigned_items, -> (ids_to_exclude = nil) do
    conditions = ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.id not in (?)", ids_to_exclude]) unless ids_to_exclude.empty?
    select('cmdb_config_items.id, cmdb_config_items.display_id, cmdb_config_items.name, cmdb_config_items.ci_type_id, location_id, cmdb_config_items.roots_ref_id, cmdb_config_items.user_id').where(conditions).preload(:location, :user).order('cmdb_config_items.created_at')
  end

  scope :cloud_assets, -> { where(roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:cloud]) }

  handle_record_not_unique({index: 'index_cmdb_config_items_on_account_id_and_identifier_hash',
    message: { base: "Asset already exists" }}, {index: 'index_cmdb_config_items_on_account_id_and_device42_id', message: { device42_id: :taken }})

  before_create :populate_asset_tag
  before_update :check_for_future_lsr, if: :lsr_conditions?
  before_update :destroy_levels_on_type_change, if: :ci_type_id_changed?
  before_update :change_author, if: Proc.new { ci_type_id_changed? && !RequestStore.read(:channel_api) }
  before_update :update_disabled_attr, unless: -> { from_workspace_archival }
  before_save :remove_invalid_group_id, if: :workspace_id_changed?
  before_save :remove_invalid_agent_id, if: :check_agent_or_group_changed
  before_save :set_usage_type, if: Proc.new {ci_type_id_changed? && !hardware?}
  before_save :set_impact
  before_save :check_for_disabled_type
  before_save :sanitize_description_field
  before_save :push_ci_process_to_set, unless: -> { new_record? }
  before_save :assign_identifier_hash, if: -> { level_field_attributes.present? }
  before_save :assign_source_asset_ids, if: -> { mkp_app_ids.present? }
  after_update :update_asset_count
  after_create -> { modify_managed_assets_count(true) }, if: -> { Account.current.itam_asset_pricing_v2? ? active_chargeable_ci? : (!is_from_import && active_chargeable_ci?) }
  after_destroy -> { modify_managed_assets_count(false) }, if: -> { active_chargeable_ci? }

  after_save :assign_level_fields

  after_commit :remove_ci_process_from_set
  after_commit :update_scan_agents, on: :update
  after_commit :remove_cmdb_requests, on: :update, if: :deleted?
  after_commit :remove_scan_agents, on: :destroy
  after_commit :clear_installed_machine, if: Proc.new{ deleted? && software? }
  after_commit :move_software_to_trash, if: Proc.new{ (deleted? && hardware?) || changed_from_computer_to_others?}
  after_commit :imc_populate_config_and_dependency, on: :update, if:-> { imc_can_populate_config_and_dependency? }
  after_commit :imc_destroy_config, on: :destroy, if:-> { imc_can_populate_config_and_dependency? }

  after_rollback :handle_managed_ci_rollback

  delegate :hostname, to: :cmdb_ci_level_1_field, allow_nil: true
  delegate :archived?, to: :workspace, prefix: true, allow_nil: true
  delegate :ref_id, to: :ci_type, prefix: true
  central_publishable central_target: :config_item, blueprint: Asset::ConfigItemBlueprint
  acts_as_datasource select_only: ["cmdb_config_items.*"], es_template: :assets_lookup_search
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }

  include ::Itil::Activities
  include ::Asset::AssignmentHistories

  class << self
    def find_by_param(token, account)
      where(display_id: token, account_id: account.id).first
    end
  
    def find_all_by_param(tokens)
      where(display_id: tokens).all
    end

    def business_impact_values
      Cmdb::ConfigItem::BUSINESS_IMPACT.map { |i| [I18n.t(i[1]), i[2]] }
    end

    def business_impact_list
      Hash[*Cmdb::ConfigItem::BUSINESS_IMPACT.map { |i| [i[2], I18n.t(i[1])] }.flatten]
    end

    def as_blueprint(view: :support)
      Asset::ConfigItemBlueprint.render_as_json(where(nil), view: view )
    end
  end

  def api_name_scoper
    self.class.where(account_id: account_id, workspace_id: workspace_id, ci_type_id: ci_type_id)
  end

  def imc_configuration_name
    'ServiceAssetConfiguration'
  end

  def imc_can_populate_config_and_dependency?
    InstanceManagement::InstanceConfiguration.where(
      entity_id: id,
      entity_type: self.class.name,
      module_type: imc_configuration_name
    ).exists?
  end

  def imc_populate_config_and_dependency
    instance_config = fetch_instance_config
    compute_dependencies(instance_config)
  end

  def imc_destroy_config
    fetch_instance_config&.destroy
  end

  def fetch_instance_config
    InstanceManagement::InstanceConfiguration.find_by(
      entity_id: id,
      entity_type: self.class.name,
      module_type: imc_configuration_name
    )
  end

  def generate_api_name(base_api_name)
    return nil unless base_api_name
    self.api_name = "#{base_api_name}#{API_NAME_INCREMENT_SEPARATOR}#{display_id}"
  end

  def is_active?
    !self.disabled && !self.deleted
  end

	def business_impact
		I18n.t(BUSINESS_IMPACT_OPTIONS_BY_KEY[impact])
	end

  def usage_type_name
    USAGE_TYPE_OPTIONS_BY_KEY[usage_type]
  end

  def workflow_owner
    Va::Config::ASSET_WORKFLOW
  end

  def impact_name
    Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[impact]
  end

  def state_name(field = nil)
    if field
      return unless field.field_type.eql?("default_asset_state")
      val = self.send(field.table_name.singularize).send(field.column_name) if self.send(field.table_name.singularize)
    else
      val = asset_state
    end
    account.ci_asset_states.find_by(state_id: val).name if val
  end

  def used_by_info
    return nil if user.blank?
    [ user.id, user.try(:deactivated_name) ]
  end

  def managed_by_info
    return nil if agent.blank?
    [ agent.id, agent.try(:deactivated_name) ]
  end

  def department_info
    return nil if department.blank?
    [ department.id, department.name ]
  end

  def group_info
    return nil if group.blank?
    [ group.id, group.name ]
  end

  def workspace_info
    workspace.nil? ? nil : WorkspaceBlueprint.render(workspace, { view: :legacy_workspace_dropdown })
  end

 	def ci_type_path_fields # array of path ci_types hash with ci_type_fields [{:id=>1, :ci_type_name=>"", :ci_field=>[]}]
 		self.ci_type.get_path_fields
 	end

 	def parse_assignment_date
 		self.assigned_on = parse_date(@assigned_on_date,@assigned_on_time)
 	end

	def activity_data_hash
		@data_hash ||= begin
			data_hash_value = generate_activity_hash
			data_hash_value[:department_id][:activity_data].merge!(itil_comment_path_hash('department', department_id,
        department_name )) if model_changes.key?(:department_id) && department_id
      data_hash_value[:group_id][:activity_data].merge!(itil_comment_path_hash('group', group_id,
        group_name )) if model_changes.key?(:group_id) && group_id
			data_hash_value
		end			
	end

	def human_display_id
    is_assets_enabled? ? "Asset-#{display_id}" : "CI-#{display_id}"
	end

	def to_s
		begin
			"#{name} (##{human_display_id})"
		rescue ActiveRecord::MissingAttributeError
			"#{id}"
		end
  end

  def to_mob_json_search
    fields = { only: [ :id, :name, :asset_tag, :description],
      methods: [ :human_display_id, :display_id, :ci_type_name, :business_impact, :used_by, :location_name, :department_name, :agent_name, :managed_by_email, :used_by, :used_by_email, :group_name, :assigned_on, :workspace_id],
      tailored_json: true
    }
    as_json( fields )
  end

  def to_ecp_json_search
    as_json(
      :only => [:id, :name],
      :methods => [:human_display_id, :ci_type_name],
      :tailored_json => true
    )
  end

  def to_asset_quick_assign_search
    as_json(
      :only => [:id, :name,:display_id],
      :methods => [:used_by, :agent_name, :department_name, :hardware?]
      )
  end

  def base_info
    as_json(
      only: [:id, :display_id, :name],
      tailored_json: true
      )
  end

  def source_asset_ids
    meta.try(:[], 'source_asset_ids') || {}
  end

  def active_contracts
    account.cmdb_contracts.exclude_archived_ws.preload([:current_data, :type]).joins([:current_data, :contract_items])
      .where(["cmdb_contract_renewals.status in (?) and history_type= ? and item_id = ? and cmdb_contracts.account_id = cmdb_contract_items.account_id ",
      [STATUS_KEYS_BY_TOKEN[:draft],STATUS_KEYS_BY_TOKEN[:pending],STATUS_KEYS_BY_TOKEN[:approved],STATUS_KEYS_BY_TOKEN[:active]], 
      HISTORY_KEYS_BY_TOKEN[:current], self.id ])
  end

    def get_ci_type_fields
  		self.ci_type.path_field_objs
  	end

  def department_name
  	department.try(:name)
  end
  alias_method :company_name, :department_name

  def to_xml(options = {})
  	options[:indent] ||= 2
  	xml = options[:builder] ||= Builder::XmlMarkup.new(:indent => options[:indent])
    xml.instruct! unless options[:skip_instruct]
    super(:builder => xml, :skip_instruct => true,:include => options[:include], :except => [:account_id, :department_id,
    			:impact, :user_id, :agent_id, :ci_type_id], :methods => export_default_methods(options[:msp_enabled])) do |xml|
    	form_recursive_tags(ci_type_path_fields, xml)
    end 
  end

  # Workflow related methods - START : these directly act on configitem entity
  alias_attribute :requester, :user
  alias_attribute :responder, :agent
  alias_attribute :responder_id, :agent_id


  def requester_has_email?
    requester && requester.email.present?
  end
  # Workflow related methods - END

  # Export Related Methods Begin

  def used_by
    user.try(:deactivated_name)
  end

  def used_by_email
    user.try(:email)
  end

  def location_name
    location.try(:name)
  end

  def agent_name
    agent.try(:deactivated_name)
  end

  def group_name
    group && group.name
  end

  def managed_by_email
    agent.try(:email)
  end

  def ci_type_name
  	ci_type.label
  end

  def user_name
    user&.name
  end

  def author_name
    return "" if (author_type.eql?("Itil::ScanAgent") || author_type.eql?("Itil::Probe::SCCM"))
    author&.name
  end
 
  def ci_usage_type
    I18n.t(USAGE_TYPE_OPTIONS_BY_KEY[usage_type])
  end

  %w(product vendor domain).each_with_index do |level_field,index|
    define_method("#{level_field}_name") do |arg=nil|
      if root_ref_id_array.include?(roots_ref_id)
        return nil if level_field.eql?("domain") && !hardware?
        association = ["itil_products","itil_vendors","domains"]
        if arg
          return unless arg.field_type.eql?("default_#{level_field}")
          field_value = self.send(arg.table_name.singularize).send(arg.column_name) if self.send(arg.table_name.singularize) 
        else
          field_type_sym = ("default_#{level_field}").to_sym
          field_value = self.send("#{indexed_fields_hash[field_type_sym]}") if indexed_fields_hash.key?(field_type_sym)
        end
        account.send(association[index]).find_by(id: field_value).try(:name) if field_value
      end
    end
  end

  # These fields are indexed in search and that's why defined dedicated methods even though they are level fields
  %w(product_id vendor_id serial_number uuid item_id imei_number).each_with_index do |level_field, index|
    define_method(level_field) do
      if root_ref_id_array.include?(roots_ref_id)
        field_types = [:default_product, :default_vendor, :default_serial_number, :default_uuid, :default_item_id, :default_imei_number]
        field_type_sym = field_types[index]
        level_field_attribute(indexed_fields_hash[field_type_sym], nil) if indexed_fields_hash.key?(field_type_sym)
      end
    end
  end

  def depreciation_type
    depreciation&.name
  end

  def machine_name(field=nil)
    if field.blank?
      return nil if ((alias_display_id = self.installed_machine_display_id) == 0)
      return account.config_items.active.find_by(display_id: alias_display_id).try(:name) unless alias_display_id.blank?
      machine_id = self.installed_machine_id
    else
      return nil unless field.field_type.eql?("default_installed_machine")
      machine_id = self.send(field.table_name.singularize).send(field.column_name) if self.send(field.table_name.singularize) 
    end
    machine_id ? account.config_items.active.find_by(id: machine_id).try(:name) : nil
  end
  alias :installed_machine_name :machine_name

  def asset_state(str = :default_asset_state)
    self.send("#{indexed_fields_hash[str]}") if hardware? && indexed_fields_hash.key?(str)
  end

  def quantity
    self.cmdb_ci_level_0_field.send(Cmdb::CiLevel_0Field.quantity_field) if self.roots_ref_id == CI_TYPES[:consumable]
  end

  def state
    cmdb_ci_level_0_field.send(Cmdb::CiLevel_0Field.consumable_state_field) if roots_ref_id == CI_TYPES[:consumable]
  end

  def mac_addresses(mac_address_list = [])
    return [] if !hardware?
    mac_address_list << self.send("#{indexed_fields_hash[:default_mac_address]}") if indexed_fields_hash.key?(:default_mac_address)
    network_adapters = cmdb_components.find_by(component_type: Cmdb::Component::COMP_CONFIG[:network_adapter][:id])

    if network_adapters
      network_adapters.data_set.each do |key, value|
        mac_address_list << value['mac_address']
      end
    end
    mac_address_list.compact.uniq.first(Cmdb::CmdbConstants::SEARCH_DOC_MAX_ARRAY_SIZE)
  end

  def ip_addresses(ip_address_list = [])
    ip_address_list << safe_send("#{indexed_fields_hash[:default_ip_address]}") if indexed_fields_hash.key?(:default_ip_address)
    ip_address_list << safe_send("#{indexed_fields_hash[:default_computer_ip_address]}") if indexed_fields_hash.key?(:default_computer_ip_address)
    network_adapters = cmdb_components.find_by(component_type: Cmdb::Component::COMP_CONFIG[:network_adapter][:id])

    if network_adapters
      network_adapters.data_set.each do |_key, value|
        ip_address_list << value['ip_addr']
      end
    end
    ip_address_list.compact.uniq.first(Cmdb::CmdbConstants::SEARCH_DOC_MAX_ARRAY_SIZE)
  end

  def primary_mac_address
    case
      when ci_type.type_of_printer?
        mac_address = cmdb_ci_level_1_field&.safe_send('string_ci_03')
      when (ci_type.type_of_router? || ci_type.type_of_switch? || ci_type.type_of_access_point? || ci_type.type_of_firewall?)
        mac_address = cmdb_ci_level_1_field&.safe_send('string_ci_04')
      when ci_type.type_of_snmp?
        mac_address = cmdb_ci_level_2_field&.safe_send('string_ci_02')
    end
    mac_address
  end

  ## Accessing field values from level field attributes - Temporary till we fix Asset create callback.

  def primary_mac_address_attribute
    case
      when ci_type.type_of_printer?
        get_level_field_value(Cmdb::CiLevel_1Field, 'string_ci_03')
      when (ci_type.type_of_router? || ci_type.type_of_switch? || ci_type.type_of_access_point? || ci_type.type_of_firewall?)
        get_level_field_value(Cmdb::CiLevel_1Field, 'string_ci_04')
      when ci_type.type_of_snmp?
        get_level_field_value(Cmdb::CiLevel_2Field, 'string_ci_02')
    end
  end

  def ip_address_attribute
    return nil unless ci_type.is_snmp?
    return get_level_field_value(Cmdb::CiLevel_1Field, 'string_ci_02') if ci_type.type_of_printer?

    get_level_field_value(Cmdb::CiLevel_1Field, 'string_ci_03')
  end

  def serial_number_attribute
    return nil unless hardware?

    get_level_field_value(Cmdb::CiLevel_0Field, Cmdb::CiLevel_0Field.serial_number_field)
  end

  def compute_item_id_attribute
    get_level_field_value(Cmdb::CiLevel_1Field, Cmdb::CiLevel_1Field.compute_item_id_field)
  end

  def cloud_item_id_attribute
    return nil unless cloud?
    return nil unless ci_type.type_of_default_first_level_cloud_type?

    get_level_field_value(Cmdb::CiLevel_1Field, Cmdb::CiLevel_1Field.cloud_item_id_field)
  end

  def get_level_field_value(level_field_class, column_name)
    return nil unless level_field_attributes

    table_name = level_field_class.table_name
    return nil unless level_field_columns.key?(table_name)

    level_field_attributes[level_field_columns[table_name].invert[column_name.to_s]].presence
  end

  ################

  def es_fields_to_update(level)
    @character_fields ||= Cmdb::CiTypeField::CHARACTER_FIELDS.map(&:to_sym)
    @es_fields_to_update = @character_fields
    @es_fields_to_update.push(Cmdb::CiLevel_0Field.installed_machine_field) if software?
    if level == 0
      @es_fields_to_update |= Cmdb::CmdbConstants::CI_LEVEL0_COMPUTE_STRING_FIELD_COLUMNS
    elsif level == 1
      @es_fields_to_update |= Cmdb::CmdbConstants::CI_LEVEL1_COMPUTE_STRING_FIELD_COLUMNS
    end

    @es_fields_to_update
  end
  
  def ci_level_field_values(level_fields_value = [], discard_special_fields = false)
    (0..self.ci_type.ancestry_depth).each do |i| 
      es_fields = selectable_es_fields(i, discard_special_fields)
      record = "Cmdb::CiLevel_#{i}Field".constantize.select([es_fields.join(",")]).where(account_id: account_id, config_item_id: id).first
      if record
        rec_hash = (record.attributes.delete_if { |k,v| v.nil? }).keys.map!(&:to_sym)
        (rec_hash & es_fields).each { |header| level_fields_value << record.send(header).to_s }
      end
     end
    level_fields_value.uniq
  end

  def ci_level_fields
    ci_level_field_values([], true)
  end

  def selectable_es_fields(level, discard_special_fields)
    es_fields = es_fields_to_update(level)
    return es_fields unless discard_special_fields
    es_fields - (dont_care_level_fields["cmdb_ci_level_#{level}_fields"] || [])
  end

  def level_fields_and_values
    table_name_to_fields = ci_type.all_level_fields.group_by(&:table_name)
    table_name_to_fields.each_with_object([]) do |(table_name, fields), result|
      next unless (table_fields = public_send(table_name.singularize))
      fields.each do |field|
        level = TABLE_NAME_TO_LEVEL[table_name]
        field_value = fetch_lookup_field_value(field, table_fields[field.column_name])
        result << construct_level_field_hash(field, field_value, level)
        field.nested_fields.each do |nested_field|
          result << construct_level_field_hash(nested_field, table_fields.send(nested_field[:column_name]), level, true)
        end
      end
    end
  end

  def construct_level_field_hash(field, value, level, is_nested_field = false)
    type, col_type, type_field = is_nested_field ? ['nested_nested_fields', 'dropdown', :ci_type_field_id] : [field.field_type, field.col_type, :ci_type_id]
    field_details = field.slice(:id, :name, :label, type_field)
    value = CGI.unescapeHTML(value) if field.try(:field_type).eql?('custom_dropdown') && value.present?
    field_details.merge!({column: field.column_name, type: type, col_type: col_type, level: level, value: value})
  end

  def level_field_values_public_api(level_fields_mapping, asset_states, domain_names, hardware_id, association = false)
    type_fields_hash = level_field_values(level_fields_mapping[ci_type_id], association)
    return type_fields_hash if type_fields_hash.blank?
    hardware_fields(type_fields_hash, asset_states, domain_names, hardware_id, association) if hardware?
    services_fields(type_fields_hash) if services?
    type_fields_hash.each { |key, value| type_fields_hash[key] = value.to_f if value.is_a?(BigDecimal) }
    type_fields_hash
  end

  def hardware_fields(type_fields_hash, asset_states, domain_names, hardware_id, association = false)
    type_fields_hash.merge!(association ? {depreciation: {id: depreciation_id, name: depreciation&.name.to_s}, salvage: salvage} : {depreciation_id: depreciation_id, salvage: salvage})
    key = "domain_#{hardware_id}"
    type_fields_hash[key] = domain_names[type_fields_hash[key]]
    key = "asset_state_#{hardware_id}"
    type_fields_hash[key] = asset_states.is_a?(Hash) ? asset_states[type_fields_hash[key]] : asset_states
  end

  # Added for portal customisation drop
  def self.filter_user_assets(_per_page = self.per_page, _page = 1)
    paginate :per_page => _per_page, :page => _page
  end

  def to_liquid
    @config_item_drop ||= Asset::ConfigItemDrop.new self
  end

  def methods_for_as_json
    @@index_methods ||= [:department_name, :used_by, :business_impact, :agent_name, :levelfield_values, :ci_type_name, :product_name, :vendor_name, :state_name, :location_name, :health ]
  end

  def to_esv2_json
    as_json(
      root: false,
      tailored_json: true,
      methods: [ :human_display_id, :product_name, :product_id, :vendor_name, :vendor_id, :state_name,
        :domain_name, :mac_addresses, :serial_number, :ci_level_fields, :installed_machine_name,
        :aws_account_name, :aws_region_name,:operating_system, :location_name, 
        :ci_type_name, :department_name, :used_by, :used_by_email, :managed_by_email, :agent_name, :group_name, :health,
        :uuid, :item_id, :ip_addresses, :imei_number, :ci_type_ref_id],
      only: indexed_ci_attributes,
    ).merge(scan_agent_attr).to_json
  end

  def operating_system
    cmdb_ci_level_1_field.send("#{Cmdb::CiLevel_1Field.operating_system_field}") if self.hardware? && cmdb_ci_level_1_field
  end

  def populate_asset_tag
    if asset_tag.blank?
      @asset_tag_options = Cmdb::CiTypeField.asset_tag_options
      self.asset_tag = "#{@asset_tag_options[:prefix]}#{display_id}" if @asset_tag_options[:auto_generate]
    else
      @user_populated_asset_tag = true
    end
  end

  def to_param
    display_id ? display_id.to_s : nil
  end

  def enable_ci?
    return (!itil_subscription&.asset_limit_reached? || !chargeable_ci? )
  end

  def excluded_ci?(ref_id = self.roots_ref_id)
    [CI_TYPES[:software], CI_TYPES[:consumable], CI_TYPES[:document], CI_TYPES[:services], CI_TYPES[:network], CI_TYPES[:others] ].include?(ref_id) 
  end

  def get_path
    "/cmdb/items/#{self.display_id}"
  end

  def lookup_fields(value)
    field = Account.current.ci_type_fields_from_cache.detect { |f| f.name == value[:name] }
    send(field['table_name'].singularize)[field['column_name']]
  end

  def update_to_lf=(values)
    self.level_field_attributes = {} if level_field_attributes.nil?
    level_field_attributes[values[:name]] = values[:value]
  end

  def associated_software(detailed = true)
    table_name = "cmdb_ci_level_0_fields"
    installed_machine_column_name = "#{table_name}.#{Cmdb::CiLevel_0Field.installed_machine_field.to_s}"
    select = nil
    if detailed
      field_details = get_field_details(software_citype)
      select = [ "#{table_name}.#{field_details[:expiry_date_details].column_name} as expiry_date, 
                  #{table_name}.#{field_details[:product_details].column_name} as product_id,
                  #{table_name}.#{field_details[:vendor_details].column_name} as vendor_id, 
                  #{table_name}.#{field_details[:license_type_details].column_name} as ci_license_type, 
                  #{installed_machine_column_name} as ci_installed_machine, 
                  #{table_name}.#{field_details[:version_details].column_name} as ci_version, cmdb_config_items.*" ]
    end
    account.config_items.active
      .joins("INNER JOIN cmdb_ci_level_0_fields ON cmdb_config_items.id = cmdb_ci_level_0_fields.config_item_id AND cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id")
      .where(ActiveRecord::Base.send(:sanitize_sql_array, ["#{installed_machine_column_name} = ? and cmdb_config_items.roots_ref_id = ?", self.id, CI_TYPES[:software]]))
      .select(select).readonly(false)
  end

  def associated_software_count
    account.config_items.active.joins(:cmdb_ci_level_0_field).where(ActiveRecord::Base.send(:sanitize_sql_array, [
      "cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.installed_machine_field.to_s} = ? and cmdb_config_items.roots_ref_id = ?", 
      self.id, CI_TYPES[:software]])).count
  end

  %W(hardware software cloud services).each do |type|
    define_method("#{type}?") do
      self.roots_ref_id == CI_TYPES[type.to_sym]
    end
  end

  # if ci_type.is_type? returns an object instead of boolean, we can make use the instance variable
  # so that ci_type.is_type will be called only once per config_item instance.
  %W(computer vmware_server aws aws_vm azure_vm vmware_vcenter_vm virtual_machine host vmware_vcenter_host compute_aws_vm compute_azure_vm compute_vmware_vcenter_vm compute_vmware_vcenter_host).each do |type|
    define_method("is_#{type}?") do
      ci_type.send("is_#{type}?")
    end
  end

  def installed_machine_id
    @installed_machine ||=  unless level_field_attributes.nil?
                              level_field_attributes["installed_machine_#{account.ci_types.find_by(ref_id: roots_ref_id).id}"]
                            else
                              self.cmdb_ci_level_0_field ? self.cmdb_ci_level_0_field.send(Cmdb::CiLevel_0Field.installed_machine_field) : nil 
                            end if self.software?
  end

  def calculate_depreciation
    return unless (self.depreciation_id && self.cmdb_ci_level_0_field)
    data = account.ci_type_fields.select("column_name,field_type").joins("join cmdb_ci_types on cmdb_ci_type_fields.account_id=cmdb_ci_types.account_id and cmdb_ci_type_fields.ci_type_id = cmdb_ci_types.id") 
      .where("ref_id = ? and field_type in ('default_cost','default_acquisition_date')", CI_TYPES[:hardware]).order("field_type desc").all
    cost = self.cmdb_ci_level_0_field.send(data[0].column_name)
    # return unless cost #NOT NEEDED AS THE CHECK HAS BEEN INCLUDED IN UI _root_fields.html.erb
    acq_date = self.cmdb_ci_level_0_field.send(data[1].column_name)
    calculate_book_value(self.depreciation,cost,self.salvage,acq_date)
  end

  Cmdb::CmdbHelper::DISCOVERY_AUTHORS.each do |key, value|
    define_method :"authored_by_#{value}?" do
      self.author_type == key
    end
  end

  def expense_details
    expense_map = hardware? ? reports_hardware_cost : reports_default_cost
    expense_map[:cost] = reports_cost
    expense_map
  end

  def product_acquisition_mode
    return nil unless acq_mode_supported?
    product_id = cmdb_ci_level_0_field.send(Cmdb::CiLevel_0Field.product_field)
    mode = Itil::Product.find_by(id: product_id).try(:acq_mode) if product_id
    Itil::Product::MODE_NAMES_BY_KEY[mode]
  end

  def managed_by_native_sources?
    Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL.include?(detect_source) || (Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL & sources.pluck(:name)).present?
  end

  def created_by
    # To-Do: check and remove if this is not needed while working on workflow and placeholders
    if Cmdb::CmdbHelper::DISCOVERY_AUTHORS.key?(author_type)
      I18n.t("cmdb.items.filters.#{Cmdb::CmdbHelper::DISCOVERY_AUTHORS[author_type]}_label")
    else
      I18n.t("cmdb.items.filters.user_label")
    end
  end

  def aws_region
    Itil::AwsConstants::REGION_NAMES_BY_ID[self.cmdb_ci_level_1_field.bigint_ci_01] if self.cmdb_ci_level_1_field && self.cmdb_ci_level_1_field.bigint_ci_01
  end

  def move_software_to_trash
    associated_software(false).each do |software_ci|
      software_ci.update_attribute(:deleted, true)
      software_ci.publish_to_rabbitmq("cmdb","update") if Thread.current[:scanned]
    end
    self.cmdb_software.destroy if self.cmdb_software
  end

  def relationships
    all_relationships = []
    fwd_relnships = self.ci_relationships.includes(:secondary)
    bwd_relnships = self.reverse_ci_relationships.includes(:primary)
    fwd_relnships.map do |fwd_relnship|
      linked_to = fwd_relnship.secondary.is_a?(Cmdb::ConfigItem) ? { config_item: { display_id: fwd_relnship.secondary.display_id } } : { "#{fwd_relnship.secondary.class.table_name.singularize}" => { id: fwd_relnship.secondary.id } }
      all_relationships << { id: fwd_relnship.id,
                             relationship_type: 'forward_relationship',
                             relationship_type_id: fwd_relnship.relationship_id
                           }.merge(linked_to)
    end
    bwd_relnships.map do |bwd_relnship|
      linked_to = bwd_relnship.primary.is_a?(Cmdb::ConfigItem) ? { config_item: { display_id: bwd_relnship.primary.display_id } } : { "#{bwd_relnship.primary.class.table_name.singularize}" => { id: bwd_relnship.primary.id } }
      all_relationships << { id: bwd_relnship.id,
                             relationship_type: 'backward_relationship',
                             relationship_type_id: bwd_relnship.relationship_id
                           }.merge(linked_to)
    end
    all_relationships
  end

  def level_field_values(asset_fields, association = false)
    return {} if asset_fields.blank?
    OpenTelemetry.tracer_provider.tracer.in_span("Custom/AssetIndex/level_field_values/hash_population") do
      asset_fields.each_with_object({}) do  |field,values|
        # If it is changed, make sure the asset index api v1/v2 performance
        value = get_field_value(field, association)
        value = CGI.unescapeHTML(value) if field['field_type'].eql?('custom_dropdown') && value.present?
        values[field['name']] = value
      end
    end
  end

  def get_field_value(field, association)
    if Account.current.itam_asset_custom_lookup? && Current.private_api? && field['field_type'].eql?('custom_lookup')
      get_lookup_field_value(field)
    else
      if association && %w(default_product default_vendor).include?(field['field_type'])
        objectify_value(field)
      else
        safe_send(field['table_name'].singularize)[field['column_name']] rescue nil
      end
    end
  end

  def get_lookup_field_value(field)
    field_value = safe_send(field['table_name'].singularize)[field['column_name']] rescue nil
    return nil if field_value.blank?
    get_value_by_lookup_field_name(field['name'], field_value)
  end

  def objectify_value(field)
    begin
      cmdb_ci_level_0_field.try(:[], field['column_name']).present? ? { id: cmdb_ci_level_0_field[field['column_name']], name: safe_send("#{field['field_type'].sub("default_", '')}_name").to_s } : {}
    rescue
      nil
    end
  end

  def custom_field(args)
    (level_field_attributes && level_field_attributes.key?(args[:name])) ? level_field_attributes[args[:name]] : level_fields_hash[args[:name]]    
  end

  def custom_field=(args)
    self.level_field_attributes = {} if level_field_attributes.nil?
    level_field_attributes[args[:name]] = args[:value]
  end

  def deactivated_asset?
    deleted? || disabled? || trashed?
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  def workspace_name
    workspace.try(:name)
  end

  def trigger_post_addition_callbacks
    update_es_index
    push_to_central_v2
  end

  def trigger_post_modification_callbacks
    update_es_index
    push_to_central_v2
  end

  # Sandbox validations
  def trigger_create_validations
    @ci_table_column_mappings = {}
    get_ci_type_table_column_mappings(ci_type)
    sb_serial_number_occupied? if hardware?
    installed_machine_validation if software?
    default_fields_uniqueness
    check_for_mandatory_field
  end

  def get_ci_type_table_column_mappings(ci_type)
    return @ci_table_column_mappings[ci_type.id] if @ci_table_column_mappings.key?(ci_type.id)
    table_column_mappings = {}
    fields = Account.current.cmdb_fields_from_cache
    fields.each do |_type, field|
      table_column_mappings[field.table_name] ||= {}
      table_column_mappings[field.table_name][field.name] = field.column_name
    end
    @ci_table_column_mappings[ci_type.id] = table_column_mappings
  end

  # overridden here due to field_name assignment issue
  def sb_serial_number_occupied?
    return unless level_field_attributes.presence
    field = account.cmdb_fields_from_cache[:default_serial_number]
    field_name = @ci_table_column_mappings.dig(ci_type.id, field.table_name, field.name).presence || field.name
    (level_field_attributes[field_name] = filter_serial_number(level_field_attributes[field_name]) || '') if level_field_attributes[field_name]
    return if level_field_attributes[field_name].blank?
    serial_number = Cmdb::CiLevel_0Field.serial_number_table_column
    conditions = " #{serial_number} is not null and #{serial_number} = ? and roots_ref_id = ? "
    conditions << " and config_item_id <> #{id}" if !new_record?
    errors.add(:serial_number, 'must be unique') if account.ci_level_0_fields.select(:id).where([conditions, level_field_attributes[field_name], CI_TYPES[:hardware]]).first
  end

  def populate_configuration?
    populate_config
  end

  def scan_agent_attr
    return {} unless scan_agent
    scan_agent.attributes.slice('id', 'status', 'updated_at').each_with_object({}) { |(key, value), result| result["scan_agent_#{key}"] = value }
  end

	private

  def format_api_name
    unique_id =
    if hardware?
      if ci_type.compute_cloud?
        compute_item_id_attribute
      else
      ci_type.is_snmp? ? primary_mac_address_attribute || (ip_address_attribute unless Account.current.features_included?(:snmp_discovery_skip_match_ip)) : serial_number_attribute
      end
    elsif cloud?
      cloud_item_id_attribute
    end
    generatable_api_name = unique_id.presence || name
    [ci_type.api_name, trim_api_name(self.class.api_name_formator(generatable_api_name), length: 178)].compact.join(API_NAME_MODULE_SEPARATOR)
  end

  def self.referenced_field_values(table_mapping, referenced_ids)
    table_name = table_mapping[:table]
    scope = table_mapping[:scope]
    lookup_column = table_mapping[:column] || :id
    Account.current.public_send(table_name).where(scope).where("#{lookup_column}": referenced_ids).index_by(&:"#{lookup_column}")
  end

   def assign_primary_workspace
    self.workspace_id = Workspace.primary_workspace.display_id unless workspace_id
   end

   def invalid_workspace?
    return if workspace_id.present? && workspace_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && Account.current.all_ws_from_cache_by_display_id.key?(workspace_id.to_i)
    errors.add(:workspace_id, 'Invalid workspace')
   end

   def asset_workspace_state
    return unless workspace&.archived?
    Rails.logger.error("DELETED WORKSPACE UPDATE => WORKSPACE_ID #{workspace&.display_id} ASSET_ID => #{display_id}")
    errors.add(:workspace_id, I18n.t('cmdb.archived_workspace_asset', workspace_id: workspace&.display_id)) and return false
   end

    def reports_cost
      if hardware? || software? || cloud?
        cmdb_ci_level_0_field&.decimal_ci_01.try(:to_f)
      elsif business_service_item?
        cmdb_ci_level_1_field&.decimal_ci_02.try(:to_f)
      end
    end

    def business_service_item?
      roots_ref_id == Cmdb::CmdbConstants::CI_TYPES[:services] &&
      ci_type.path.pluck(:ref_id).include?(Cmdb::CmdbConstants::CI_TYPES[:business_service])
    end

    def reports_hardware_cost
      map = cmdb_expenses.group(:expense_type).sum(:cost)
      { disposal_cost: map[Cmdb::Expense::EXPENSE_TYPE_OPTIONS_BY_TOKEN[:disposal]].try(:to_f),
        maintenance_cost: map[Cmdb::Expense::EXPENSE_TYPE_OPTIONS_BY_TOKEN[:maintenance]].try(:to_f),
        other_cost: map[Cmdb::Expense::EXPENSE_TYPE_OPTIONS_BY_TOKEN[:others]].try(:to_f),
        support_cost: map[Cmdb::Expense::EXPENSE_TYPE_OPTIONS_BY_TOKEN[:support]].try(:to_f),
        book_value: calculate_depreciation.try(:to_f) }
    end

    def reports_default_cost
      {disposal_cost: nil, maintenance_cost: nil, other_cost: nil, support_cost: nil, book_value: nil}
    end

    def acq_mode_supported?
      (hardware? || software? || roots_ref_id == Cmdb::CmdbConstants::CI_TYPES[:consumable]) && cmdb_ci_level_0_field
    end

    def root_ref_id_array
      @root_ref_id_array ||= [CI_TYPES[:hardware], CI_TYPES[:software], CI_TYPES[:consumable], CI_TYPES[:cloud]]
    end

    def form_recursive_tags(ci_types, x)
      ci_type_hash = ci_types.first
      x.tag!(ci_type_hash[:ci_type_name]) do
        ci_type_hash[:ci_field].each do |field|
          next if field.deleted?
          name, value = if field.field_type.eql?("default_product")
              ["product-name", product_name(field)]
            elsif field.field_type.eql?("default_vendor")
              ["vendor-name", vendor_name(field)]
            else
              [ field.label.gsub(/[^0-9A-Za-z_$]/,"").downcase, 
                  (self.send(field.table_name.singularize) && self.send(field.table_name.singularize).send(field.column_name))]
            end
          x.tag!(name, value) unless value.blank?
          if field.field_type.eql?("nested_field")
            field.nested_fields.each do |nested_field|
              next if nested_field.deleted?
              nested_field_value = (self.send(nested_field.table_name.singularize) && 
                self.send(nested_field.table_name.singularize).send(nested_field.column_name))
              x.tag!(nested_field.label.gsub(/[^0-9A-Za-z_]/, ''), nested_field_value) unless nested_field_value.blank?
            end
          end
        end
        ci_types.delete_at(0)
        form_recursive_tags(ci_types,x) unless ci_types.blank?
      end
    x
  end

    def destroy_levels_on_type_change
      old_ci_type = Cmdb::CiType.find_from_cache({id: model_changes[:ci_type_id][0]})
      new_ci_type = Cmdb::CiType.find_from_cache({id: model_changes[:ci_type_id][1]})
      destroy_level_array = []
      if old_ci_type.root_id != new_ci_type.root_id
        destroy_level_array = (0..old_ci_type.ancestry_depth).to_a
      else
        common_ancestor_level = (new_ci_type.path_ids & old_ci_type.path_ids).size
        destroy_level_array = (common_ancestor_level..old_ci_type.ancestry_depth).to_a
      end
      destroy_level_array.each do |level|
        level_field = "cmdb_ci_level_#{level}_field"
        send(level_field).destroy if send(level_field)
      end
    end

    def serial_number_occupied?
      if level_field_attributes
        field = account.cmdb_fields_from_cache[:default_serial_number]
        (level_field_attributes[field.name] = filter_serial_number(level_field_attributes[field.name]) || "") if level_field_attributes[field.name]
        unless level_field_attributes[field.name].blank?
          return if skip_serial_number_validation
          serial_number = Cmdb::CiLevel_0Field.serial_number_table_column
          conditions = "#{serial_number} = ? and roots_ref_id = ?"
          matching_records = account.ci_level_0_fields.select(:id, :config_item_id).where([conditions, level_field_attributes[field.name], CI_TYPES[:hardware]])
          matching_records = matching_records.reject { |record| record.config_item_id == id } unless new_record?
          errors.add(:serial_number, " must be unique") if  matching_records.present?
        end
      end
    end

    # RECON case to skip serial number validation:
    # step 1: Probe without CloudInfo creates a computer asset.
    # step 2: Cloud discovery creates a compute asset with Instance ID for the same asset.
    # step 3: Now, probe comes with CloudInfo for the same asset. Finds the asset with Instance ID and tries to update it. Update will fail because the serial number is already taken by computer asset created in step 1.
    def skip_serial_number_validation # skipping serial number validation for update operation from native discovery or from cloud discovery or if the serial number is not changed.
      is_computer? && (!new_record? && (from_cloud_discovery || from_discovery || !serial_number_changed?))
    end

    def serial_number_changed?
      cmdb_ci_level_0_field.safe_send(Cmdb::CiLevel_0Field::serial_number_field) != level_field_attributes[account.cmdb_fields_from_cache[:default_serial_number].name]
    end

    def default_fields_uniqueness
      unique_fields = account.ci_type_fields.where(is_unique: true, ci_type_id: [nil, 0]) # TO-DO: remove nil after ci_type_id migration from nil to 0
      unique_fields.each do |field|
        next unless self["#{field.column_name}"].present?
        conditions =  " #{field.column_name} = ?"
        conditions << " and id <> #{self.id}" if !new_record?
        errors.add(:base, I18n.t('cmdb.items.field_unique_error',  :field => I18n.t('cmdb.ci_type_fields.#{field.field_type}', :default => field.label))) if account.config_items.select(:id).where([conditions, self["#{field.column_name}"].downcase]).first
      end
    end

    def ec2_ebs_rds_uniqueness
      if cloud?
        unique_field = ci_type.unique_field
        if unique_field && level_field_attributes
          unless level_field_attributes[unique_field.name].blank?
            condition = <<-COND.gsub(/\s+/,' ') 
              #{unique_field.table_name}.#{unique_field.column_name} = ? and
              cmdb_config_items.ci_type_id in (?)
            COND
            condition << " and cmdb_config_items.id <> #{self.id}" unless new_record?
            path_ids = ci_type.path.at_depth(2)[0].subtree_ids
            ci = account.config_items.select('cmdb_config_items.id').joins(unique_field.table_name.singularize.to_sym)
              .where([condition,level_field_attributes[unique_field.name],path_ids]).first
            errors.add(unique_field.label," must be unique") if ci
          end
        end
      end
    end

    def generate_activity_hash
    current_user = User.current || sys_user
    msp_enabled = account.features_included?(:msp_plugin)
    {
    :initial => {:owner => current_user, :description => 'itil.activities.config_item.new_item.long',
    			 :short_desc => 'itil.activities.config_item.new_item.short',
    			 :activity_data => { :path => self.get_path, :title => "'#{self.to_s}'" } },
    :impact => { :owner => current_user, :description => 'itil.activities.config_item.impact_changed.long',
      			 :short_desc => 'itil.activities.config_item.impact_changed.short',
				 :activity_data => { :path => self.get_path, :title => "'#{self.to_s}'", 'business_impact' => business_impact } },
    :department_id => { :owner => current_user,
      					:description => (department ? ((model_changes[:department_id] && model_changes[:department_id][0].nil?) ? 'itil.activities.config_item.department.assigned.long' : 
      											'itil.activities.config_item.department.reassigned.long') : (msp_enabled ? 
                                'itil.activities.config_item.department.assigned_to_none.long_msp' : 'itil.activities.config_item.department.assigned_to_none.long')),
     						:short_desc => (department ? ((model_changes[:department_id] && model_changes[:department_id][0].nil?) ? 'itil.activities.config_item.department.assigned.short' : 
     												'itil.activities.config_item.department.reassigned.short') : ( msp_enabled ? 
                            'itil.activities.config_item.department.assigned_to_none.short_msp' : 'itil.activities.config_item.department.assigned_to_none.short')),
    						:activity_data => { :path => self.get_path, :title => "'#{self.to_s}'" } },
    :group_id => { :owner => current_user,
                :description => (group ? ((model_changes[:group_id] && model_changes[:group_id][0].nil?) ? 'itil.activities.config_item.group.assigned.long' : 
                            'itil.activities.config_item.group.reassigned.long') : 'itil.activities.config_item.group.assigned_to_none.long'),
                :short_desc => (group ? ((model_changes[:group_id] && model_changes[:group_id][0].nil?) ? 'itil.activities.config_item.group.assigned.short' : 
                            'itil.activities.config_item.group.reassigned.short') : 'itil.activities.config_item.group.assigned_to_none.short'),
                :activity_data => { :path => self.get_path, :title => "'#{self.to_s}'" } },
    :user_id => { :owner => current_user,
      					:description => (user ? ((model_changes[:user_id] && model_changes[:user_id][0].nil?) ? 'itil.activities.config_item.user.assigned.long' : 
      											'itil.activities.config_item.user.reassigned.long') : 'itil.activities.config_item.user.assigned_to_none.long'),
      					:short_desc => (user ? ((model_changes[:user_id] && model_changes[:user_id][0].nil?) ? 'itil.activities.config_item.user.assigned.short' : 
      											'itil.activities.config_item.user.reassigned.short') : 'itil.activities.config_item.user.assigned_to_none.short'),
      					:activity_data => user ? {'eval_args' => {'responder_path' => ['responder_path',{'id' => user.id, 'name' => user.name}]}, 
      						:path => self.get_path, :title => "'#{self.to_s}'"} : {:path => self.get_path, :title => "'#{self.to_s}'"} },
    :location_id => { :owner => current_user,
                      :description => (location ? ((model_changes[:location_id] && model_changes[:location_id][0].nil?) ? 'itil.activities.config_item.location.assigned.long' : 
                        'itil.activities.config_item.location.reassigned.long' ) : 'itil.activities.config_item.location.assigned_to_none.long'),
                      :short_desc => (location ? ((model_changes[:location_id] && model_changes[:location_id][0].nil?) ? 'itil.activities.config_item.location.assigned.short' :
                                          'itil.activities.config_item.location.reassigned.short') : 'itil.activities.config_item.location.assigned_to_none.short'),
                      :activity_data => { :path => self.get_path, :title => "'#{self.to_s}'", 'location' => location.try(:name)} },
    :destroyed => { :owner => current_user, :description => 'itil.activities.config_item.deleted.long',
      				:short_desc => 'itil.activities.config_item.deleted.short', :activity_data => { 'name' => self.to_s } }
    }
    end

  def remove_cmdb_requests
    cmdb_requests.destroy_all
    cmdb_impacted_service_requests.destroy_all
  end

	def method_missing(method, *args, &block)
    	begin
      		super
    	rescue NoMethodError => e
      		return level_field_attribute(method, args) if level_field_names_hash.keys.include?(method.to_s.chomp("=").chomp("?"))
      	raise e
    	end
  	end

  def sys_user
    @system_user ||= account.system_user_from_cache
  end

  def excluded_ci_type
    excluded_ci_type_cache(self.account_id)  
  end 

  def included_ci_type
    included_ci_type_cache(self.account_id)  
  end

  def update_association_es?
    Search::Association::Asset.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= Search::Association::Asset.fetch_custom_write_params(self)
  end

  def update_asset_count
    if Account.current.itam_asset_pricing_v2?
      if Account.current.itam_advanced?
        return unless @disable_changed || (model_changes.keys & managed_asset_key_changes).any? || managed_source_action
      else
        return unless @disable_changed || (model_changes.keys & managed_asset_key_changes).any?
      end
    else
      return if Account.current.itam_advanced?
      return if is_from_import && !(@disable_changed || model_changes.key?(:disabled))
      return unless @disable_changed || (model_changes.keys & managed_asset_key_changes).any? || managed_source_action
    end
    redis_action = managed_ci_transition_after_save
    redis_action = s3_type_movement if Account.current.itam_asset_pricing_v2? && redis_action.nil? && model_changes.key?(:ci_type_id)
    return if redis_action.nil?
    modify_managed_assets_count(redis_action.eql?(ASSETS_COUNTER_INCREMENT))
  end

  def managed_asset_key_changes
    if Account.current.itam_asset_pricing_v2?
      %i(deleted disabled ci_type_id)
    else
      [:ci_type_id, :deleted, :disabled, :is_discovery_enabled]
    end
  end

  def s3_type_movement
    s3_type_ids = Cmdb::CiType.aws_s3_bucket.subtree_ids
    previous_ci_type_id = model_changes[:ci_type_id].first
    current_ci_type_id = model_changes[:ci_type_id].last
    if s3_type_ids.include?(previous_ci_type_id) && !s3_type_ids.include?(current_ci_type_id) # s3 before update and not s3 after update
      ASSETS_COUNTER_INCREMENT
    elsif !s3_type_ids.include?(previous_ci_type_id) && s3_type_ids.include?(current_ci_type_id) # not s3 before update and s3 after update
      ASSETS_COUNTER_DECREMENT
    end
  end

  def managed_source_action
    current_source = detect_source
    if Account.current.itam_asset_pricing_v2?
      # this block executes only for itam advanced accounts in new pricing world
      current_source.eql?(Cmdb::CmdbHelper::DEVICE42_AUTHOR_LABEL) ? sources.pluck(:name).exclude?(current_source) : true
    else
      Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL.include?(current_source) && !sources.pluck(:name).include?(current_source)
    end
  end

  def managed_ci_transition_after_save
    if active_chargeable_ci? && !after_save_chargeable_ci? # assets moving from non-managed to managed category
      ASSETS_COUNTER_INCREMENT
    elsif after_save_chargeable_ci? && (!active_chargeable_ci? || transaction_include_any_action?([:destroy])) # assets moving from managed to non-managed category
      ASSETS_COUNTER_DECREMENT
    end
  end

  def managed_ci_transition
    if active_chargeable_ci? && !previous_chargeable_ci? # assets moving from non-managed to managed category
      ASSETS_COUNTER_INCREMENT
    elsif previous_chargeable_ci? && (!active_chargeable_ci? || transaction_include_any_action?([:destroy])) # assets moving from managed to non-managed category
      ASSETS_COUNTER_DECREMENT
    end
  end

  def modify_managed_assets_count(is_increment)
    if Account.current.itam_asset_pricing_v2?
      value = redis_incr_decr_value(is_increment)
      itil_subscription.set_asset_count(is_increment, value)
    else
      itil_subscription.set_asset_count(is_increment)
    end
    @redis_counter_updated = true
  rescue Subscription::AssetLimitError => e
    Rails.logger.tagged("RedisManagedAssetsCount") { Rails.logger.error "Subscription::AssetLimitError occurred for the account #{Account.current.id}. Error #{e.message} | Backtrace #{e.backtrace.join("\n")}" }
    @asset_limit_reached_rollback = true
    remember_transaction_record_state
    raise ActiveRecord::Rollback
  end

  def redis_incr_decr_value(is_increment)
    if model_changes.key?(:ci_type_id) && transaction_include_any_action?([:update])
      is_increment ? 0.9 : -0.9
    else
      if Cmdb::CiType.aws_s3_bucket.subtree_ids.include?(ci_type_id)
        is_increment ? 0.1 : -0.1
      else
        is_increment ? 1.0 : -1.0
      end
    end
  end

  def handle_limit_reached_rollback
    Rails.logger.tagged("RedisManagedAssetsCount") { Rails.logger.info "Assets count reached the maximum limit - rollback asset transaction for account: #{ Account.current.id }, asset: #{ id }" }
    @asset_limit_reached_rollback = nil # to avoid cascading the value to next transaction
    (errors.add(:base, I18n.t('cmdb.items.limit_reached')) and return) unless transaction_include_any_action?([:create]) # update case: return valid error response
    # chargeable asset creation happens via discovery sources and hence silently disabling the asset
    instance_variable_set(:@new_record, true)
    attributes.each { |k, _| safe_send("#{k}_will_change!") }
    self.disabled = true
    save
  end

  def handle_managed_ci_rollback
    if @asset_limit_reached_rollback
      handle_limit_reached_rollback
    elsif @redis_counter_updated
      # to capture unknown Rollbacks
      remove_others_redis_key(Itil::RedisKeys::TOTAL_ASSETS % { account_id: Account.current.id })
    end
  ensure
    remove_ci_process_from_set
  end

  # was_* will be called in validation, so we wont be having model_changes available, so using changes
  # saved_* will be called in before and after callbacks, so using model_changes which will be constructed in before_save
  %w(deleted disabled discovery_enabled).each do |attribute|
    define_method("was_#{attribute}_or_#{attribute}?") do
      attribute = attribute.eql?('discovery_enabled') ? "is_#{attribute}" : attribute
      changes.key?(attribute.to_sym) ? changes[attribute.to_sym].first : self[attribute.to_sym]
    end

    define_method("saved_#{attribute}_or_#{attribute}?") do
      attribute = attribute.eql?('discovery_enabled') ? "is_#{attribute}" : attribute
      model_changes.key?(attribute.to_sym) ? model_changes[attribute.to_sym].first : self[attribute.to_sym]
    end
  end

  def discovery_enabled?
    changes.key?("is_discovery_enabled") && changes["is_discovery_enabled"].last
  end

  %w(author_type author_id ci_type_id roots_ref_id).each { |attribute|
    define_method("old_#{attribute}") {
      model_changes[attribute.to_sym].try(:first) || self[attribute.to_sym]
    }
  }

  def scanned_ci?
    discovered_asset?(roots_ref_id, ci_type_id, author_type)
  end

  def was_scanned_ci?
    return false if @author_changed
    ref_id = old_roots_ref_id
    type_id = old_ci_type_id
    discovered_asset?(ref_id, type_id, old_author_type, true)
  end

  def discovered_asset?(ref_id, type_id, author_type, check_prev_src = false)
    ref_id == CI_TYPES[:hardware] && !excluded_ci_type.include?(type_id) && (check_prev_src ? had_managed_source : managed_by_native_sources?)
  end

  def active_chargeable_ci?
    !deleted? && !disabled? && chargeable_ci?
  end

  def chargeable_ci?
    if Account.current.itam_asset_pricing_v2?
      if Account.current.itam_advanced?
        # advanced itam source based calc excluding d42 source assets
        detect_source != Cmdb::CmdbHelper::DEVICE42_AUTHOR_LABEL && sources.pluck(:name).exclude?(Cmdb::CmdbHelper::DEVICE42_AUTHOR_LABEL)
      else
        true
      end
    else
      return false if Account.current.itam_advanced?
      !excluded_ci? && scanned_ci? && is_discovery_enabled?
    end
  end

  def previous_chargeable_ci?
    if Account.current.itam_asset_pricing_v2?
      was_chargeable = !was_deleted_or_deleted? && !was_disabled_or_disabled?
      was_chargeable = (was_chargeable && had_managed_source) if Account.current.itam_advanced?
      was_chargeable
    else
      return false if Account.current.itam_advanced?
      !excluded_ci?(old_roots_ref_id) && !was_deleted_or_deleted? && !was_disabled_or_disabled? && was_discovery_enabled_or_discovery_enabled? && was_scanned_ci?
    end
  end

  def after_save_chargeable_ci?
    if Account.current.itam_asset_pricing_v2?
      after_save_chargeable = !saved_deleted_or_deleted? && !saved_disabled_or_disabled?
      after_save_chargeable = (after_save_chargeable && had_managed_source) if Account.current.itam_advanced?
      after_save_chargeable
    else
      !excluded_ci?(old_roots_ref_id) && !saved_deleted_or_deleted? && !saved_disabled_or_disabled? && saved_discovery_enabled_or_discovery_enabled? && was_scanned_ci?
    end
  end

  def change_author
    @author_changed ||= (User.current && free_to_paid)
    self.author = User.current if @author_changed
  end

  def set_previous_sources
    if Account.current.itam_asset_pricing_v2?
      if Account.current.itam_advanced?
        self.had_managed_source = sources && sources.pluck(:name).exclude?(Cmdb::CmdbHelper::DEVICE42_AUTHOR_LABEL)
      else
        self.had_managed_source = true
      end
    else
      self.had_managed_source = (sources.pluck(:name) & Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL).present?
    end
  end
  
  def free_to_paid
    return false if Account.current.itam_asset_pricing_v2? # returning false here since there is no specific asset type as paid and not paid in new pricing
    ( discovered_asset?(self.roots_ref_id,self.ci_type_id,self.author_type) && 
      ( old_roots_ref_id != CI_TYPES[:hardware] || excluded_ci_type.include?(old_ci_type_id) ) ) 
  end

  def set_disabled_attr
    self.disabled = !enable_ci?
  end

  def update_disabled_attr
    # return if Account.current.itam_advanced? # have to remove this line and have this handling from within active/previous chargeable ci
    tmp = self.disabled
    self.disabled = !enable_ci? if !(active_chargeable_ci? && previous_chargeable_ci?) && !deleted
    @disable_changed = (tmp != self.disabled)
    model_changes[:disabled] = [tmp, disabled] if @disable_changed
    return
  end

  def set_roots_ref_id
    self[:roots_ref_id] = self.ci_type.root.ref_id
  end

  def set_impact
    self.impact ||= Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_TOKEN[:low]
  end

  def software_citype
    @software_citype ||= account.ci_types.software
  end

  def set_alias_name
    return true if managed_by_native_sources? && from_discovery # No Need to update Alias Name for the CIs which are directly updated by the Probe. from_discovery check is to allow alias_name for manual ci update
    self.roots_ref_id_changed? ? ci_prefix = self.name : (return true if (CI_TYPES[:software] != self.roots_ref_id) && !is_aws?) if !self.new_record? # #If not a new record and ci type is not changed No need to update CI other than software 
    construct_alias_name ci_prefix if(self.alias_name.nil? || !self.new_record?) # Constructing Alias Name for New CIs by User, User Updated Software CIs which are created by Probe, Updated software CIS
  end

  def construct_alias_name ci_prefix = nil
    self.alias_name = form_alias_name((ci_prefix || self.prefix) , self.suffix)
  end

  def installed_machine_validation
    conditions = self.id ? ["id <> ? AND roots_ref_id = ?", self.id, CI_TYPES[:software]] : ["roots_ref_id = ?", CI_TYPES[:software]]
    self.errors.add(:base, I18n.t("cmdb.name_combination_error")) and return false if !self.installed_machine_id.blank? && 
      account.config_items.where(conditions).where(alias_name: self.alias_name).present?
  end

  def reset_depreciation
    if self.ci_type.root.ref_id != Cmdb::CmdbConstants::CI_TYPES[:hardware]
      self.depreciation = nil
      self.salvage = nil
    end
  end

  def export_default_methods(msp_enabled)
    arr = [:used_by, :business_impact, :agent_name, :ci_type_name,:used_by_email,:managed_by_email]
    arr << (msp_enabled ? :company_name : :department_name)
    arr
  end

  def aws_account_id
    aws_type_id = account.ci_types.aws.id
    @aws_id ||=  if level_field_attributes.blank? || level_field_attributes["aws_account_#{aws_type_id}"].blank?
                    self.cmdb_ci_level_1_field ? self.cmdb_ci_level_1_field.bigint_ci_01 : nil
                  else
                    level_field_attributes["aws_account_#{aws_type_id}"]
                  end
  end

  def remove_scan_agents
    scan_agent.update_attribute(:config_item_id, nil) if scan_agent
  end

  def update_scan_agents
    scan_agent.update(config_item_id: nil) if !scan_agent_supported_ci_type? && scan_agent
  end

  def scan_agent_supported_ci_type?
    hardware? || cloud?
  end

  def check_for_future_lsr
      # Wrong error message in api v2
      # Update test case test_destroy_for_items_with_empty_mandatory_fields in assets_controller_test.rb
      asset =  self.cmdb_requests.where("cmdb_requests.requestable_type = 'Catalog::RequestedItem'  && cmdb_requests.to_date > ?",Time.now).first
      return unless asset
      errors.add(:base, I18n.t("cmdb.item_used_by_sr"))
      throw(:abort)
  end

  def lsr_conditions?
    ((usage_type_changed? && usage_type == Catalog::ItemConstants::ITEM_TYPE[:permanent]) ||
    (deleted? && usage_type == Catalog::ItemConstants::ITEM_TYPE[:loaner])) && account.features_included?(:service_catalog)
  end

  def set_usage_type
    self.usage_type = Catalog::ItemConstants::ITEM_TYPE[:permanent]
  end

  def department_used_by
    return unless (department_id_changed? || user_id_changed?)
    return if department_id.blank? || user_id.blank?
    return if account.department_users.exists?(user_id: user_id, department_id: department_id)
    return self.department_id = nil if RequestStore.read(:channel_api)
    self.errors.add(:base, I18n.t("cmdb.departmet_used_by_error"))
  end

  # attributes used below are available as alias name for asset list view query only
  Asset::Filters::Constants::REFERENCED_LEVEL_FIELDS.each do |field|
    define_method("asset_#{field.gsub("default_","")}_name") do
      self.read_attribute("asset_#{field.gsub("default_","")}_name")
    end
  end

  def clear_installed_machine
    if cmdb_ci_level_0_field && cmdb_ci_level_0_field.send("#{Cmdb::CiLevel_0Field.installed_machine_field}") 
      cmdb_ci_level_0_field.
      update(Cmdb::CiLevel_0Field.installed_machine_field => nil, :update_alias_name => true)      
    end
  end

  def changed_from_computer_to_others?
    if self.previous_changes['ci_type_id'].present? #for updates only it is true
      computer_subtree_ids = Cmdb::CiType.computer.subtree_ids # we are fetching disabled types also simply to check whether the type is under computer or not.
      computer_subtree_ids.include?(self.previous_changes['ci_type_id'][0]) && !computer_subtree_ids.include?(ci_type_id)
    end
  end

  def sanitize_description_field
    # Check placed to prevent description from saving as empty string
    return unless model_changes.key?(:description)
        self.description = nil if changes["description"].last.blank? && changes["description"].first.blank?
        model_changes.delete(:description) if model_changes[:description].last.blank? && model_changes[:description].first.blank?
  end

  def check_for_boundary_date_values
    # check placed for preventing storing dates >= 31-12-9999
    errors.add(:assigned_on, I18n.t('cmdb.invalid_date_value_err', date: DateTimeValidator::MAX_DATE_VALUE.to_datetime.strftime( AccountConstants::DATEFORMATS_TYPES[AccountConstants::DATEFORMATS[account.date_format]][:short_account_date]["12h"]))) if assigned_on.present? and !DateTimeValidator.valid_date_range?(assigned_on.to_s)# assigned_on is of ActiveSupport::Timezone. So converting it to string will yield date in YYYY-MM-DD which will be parsed on to_date
    return unless level_field_attributes
    valid_fields = valid_fields_hash(level_field_attributes.deep_dup)&.with_indifferent_access # changing _date and _time values to datetime and running validation
    get_ci_type_fields.where(col_type: 'date').pluck(:name).each do |field_name|
      errors.add(field_name.split('_')[0..-2].join('_').to_sym, I18n.t('cmdb.invalid_date_value_err', date: DateTimeValidator::MAX_DATE_VALUE.to_datetime.strftime( AccountConstants::DATEFORMATS_TYPES[AccountConstants::DATEFORMATS[account.date_format]][:short_account_date]["12h"]))) if valid_fields and valid_fields[field_name].present? and !DateTimeValidator.valid_date_range?(valid_fields[field_name])
    end
  end

  def check_for_disabled_type
    unless Cmdb::CiType.find_from_cache({ id: ci_type_id }, true)
      errors.add(:base, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('cmdb.add_ci_to_disabled_type_err')))
      throw(:abort)
    end
  end
  
  def check_for_mandatory_field
    reqrd_default_fields_names = @from_potential_services ? Cmdb::CmdbConstants::DEFAULT_MANDATORY_FIELDS : required_default_fields_name
    reqrd_default_fields_names.each do |key|
      errors.add(Cmdb::CmdbConstants::CI_DEFAULT_FIELDS[key][:column_name], I18n.t('activerecord.errors.messages.blank')) if self[Cmdb::CmdbConstants::CI_DEFAULT_FIELDS[key][:column_name]].blank?
    end
  end

  def check_enable_ci?
    self.errors.add(:base, I18n.t("cmdb.items.limit_reached")) unless enable_ci?
  end

  def moved_to_trash?
    (deleted_changed? || disabled_changed?) && !active?
  end

  def permanent_delete?
    trashed_changed? && !active?
  end

  def restore?
    (deleted_changed? || disabled_changed?) && active?
  end

  def active?
    deleted == false && disabled == false
  end

  def check_agent_or_group_changed
    (group_id_changed? || agent_id_changed?)
  end

  def remove_invalid_agent_id
    return unless group_id && agent_id
    self.agent_id = nil unless account.agent_groups.where(user_id: agent_id, group_id: group_id, observer: false).exists?
  end

  def remove_invalid_group_id
    return if workspace.groups_from_cache.detect { |grp| grp.id == group_id }.present?
    self.group_id = nil
  end

  def regenerate_asset_tag?
    @asset_tag_options ||= Cmdb::CiTypeField.asset_tag_options
    @asset_tag_options[:auto_generate] && !@user_populated_asset_tag
  end

  def assigning_deactivated_user?
    deactivated_agents = account.deactivated_agents_from_cache
    if agent_id_changed? && agent_id && deactivated_agents.detect { |agent| agent.user_id == agent_id }.present?
      self.errors.add(:agent_id, I18n.t("js_translations.deactivation.agent_msg"))
    end
    return unless user_id_changed? && user_id
    errors.add(:user_id, I18n.t("js_translations.deactivation.agent_msg")) if deactivated_agents.detect { |agent| agent.user_id == user_id }.present?
    errors.add(:user_id, I18n.t("js_translations.deactivation.user_msg")) if user.deactivated_requester?
  end

  def assign_identifier_hash
    return if (from_discovery && cloud?) || from_cloud_discovery || is_identifier_hash_updated # for cloud asset created or updated by discovery, identifier hash is set directly
    self.identifier_hash = Asset::IdentifierHashGeneratorService.call(self)
  end

  def assign_source_asset_ids
    self.meta = meta.present? ? meta.merge({ source_asset_ids: mkp_app_ids }) : { source_asset_ids: mkp_app_ids }
  end

  # Sandbox changes tracking
  def diff_allowed
    Account.current.sandbox_assets?
  end

  def config_module_type
    :AssetConfiguration
  end

  def upsert_cloud_source_mappings
    author = RequestStore.store[:discovery_author]
    return if author.blank?
    source_id = author_source_id(author)
    Rails.logger.error("Unable to find source id for author #{author} , skipping upsert_cloud_source_mappings, Account: #{Account.current.id}, Asset: #{id}") and return if source_id.blank?
    discovery_source_mapping = source_mappings.find_by(source_id: source_id)
    if discovery_source_mapping.present?
      discovery_source_mapping.update!(source_account_id: source_account_id)
    else
      source_mappings.create(source_id: source_id, source_account_id: source_account_id)
    end
  end

  def author_source_id(author)
    # Need to lookup value from itil_field_choices table
    # source_id = Cmdb::ConfigItemSource.find_by(value: author).choice_id
    Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_LABEL[author]
  end

  def author_source_id_by_type(author_type)
    Cmdb::CmdbHelper::SOURCE_ID_BY_AUTHOR_TYPE[author_type]
  end

  # Overrided this method from Itil::Activities
  # Remove this method after assignment histories data are migrated.
  def create_log(asset_obj, data_hash)
    if user_assignment_activity?(data_hash)
      @user_assignment_activity = asset_obj.activities.create(description: data_hash[:description], short_descr: data_hash[:short_desc], user: data_hash[:owner], activity_data: data_hash[:activity_data]) if asset_obj && data_hash[:owner]
    else
      super(asset_obj, data_hash)
    end
  end

  def user_assignment_activity?(data_hash)
    ['itil.activities.config_item.user.assigned.long', 'itil.activities.config_item.user.reassigned.long', 'itil.activities.config_item.user.assigned_to_none.long'].include?(data_hash[:description])
  end

  def fetch_lookup_field_value(field, field_value)
    return field_value unless field.field_type == 'custom_lookup' && field_value.present?

    data_source = field[:field_options][:data_source].to_i
    data_source_token = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source]

    if data_source_token == :agent_groups
      DATA_SOURCE_CLASSES[data_source].constantize.find(field_value)&.name
    else
      get_value_by_lookup_field_name(field['name'], field_value)&.dig(:value)
    end
  end
end
