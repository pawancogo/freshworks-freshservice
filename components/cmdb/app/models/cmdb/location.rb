class Cmdb::Location < ApplicationRecord
 
 	include Itil::SaveModelChanges
 	include Cmdb::CmdbHelper
 	include FsRabbitMq::Utils
 	include FsRabbitMq::Subscribers::Itil::LocationUser::Reports
 	include FsRabbitMq::Publisher
 	include LookupFields::ActsAs::Datasource
	include ::UtilityConcerns::CentralService
	include Enrichment::Constant
	include ::InstanceManagementConcerns::SandboxConcern
	include ::InstanceManagementConcerns::ApiNameGenerator
	include ::InstanceManagement::ConfigurationConcern
	include ::WorkspaceConcerns::DefaultWorkspaceGenerator
	include Search::Association::Index
  include Search::ElasticSearchIndex

 	xss_sanitize only: [:name, :email, :contact_name, :phone], plain_sanitizer: [:name, :email, :contact_name, :phone]
	self.table_name = "cmdb_locations"
	mod :cmdb_locations
  attr_accessor :skip_ancestry_check, :skip_workspace_id_validation, :highlight_name, :primary
	validates_presence_of :name
	# validates_uniqueness_of :name, :scope => [:account_id], :case_sensitive => false
  validate :validate_workspace_id, on: [:create, :update], unless: :skip_workspace_id_validation

	before_destroy :check_for_associated_cis
	before_destroy :check_for_associated_users
	before_destroy :check_for_associated_buildings, if: -> { account.itam_powered_from_device42? }
  before_destroy_for_account :check_for_primary_location, mode: :msp

	belongs_to_account
	belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
	has_one :address, :class_name => 'Address', :as => 'addressable', :dependent => :destroy
  has_many :config_items, class_name: 'Cmdb::ConfigItem'
  has_many :probes, class_name: 'Itil::Probe'
  has_many :users, class_name: 'User'

	has_ancestry(:cache_depth => true)
	handle_sandbox_operation
	populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

	after_destroy :check_and_manual_publish_to_rmq, :nullify_dependencies

	after_commit :update_users_association_es, if: :update_users_association_es?

	before_validation :validate_parent_update, on: :update, if: :check_ancestry_changed?

	before_validation :check_ancestry_depth, on: [ :create, :update ]
	before_save :validate_name, :if => :name_or_ancestry_changed?

	central_publishable central_target: :cmdb_location, blueprint: Cmdb::LocationBlueprint
	acts_as_datasource select_only: [:id, :name, :workspace_id], finder: ['cmdb_locations.name'], finder_msp: ['cmdb_locations.name', 'workspaces.name'], es_template_msp: :full_text_search
	alias_attribute :title, :name
  after_commit_for_account :mark_location_as_primary, if: -> { instance_variable_get(:@primary) }, mode: :msp, on: [:create, :update]

 	class << self		
 		def add_loc(arg_hash,arr)
			arg_hash.each {|parent,child_hash| add_loc(child_hash, arr << [parent.id,parent.name,"level" + parent.ancestry_depth.to_s])}			
		end
		
		def get_locations account, arr = []
			add_loc(account.cmdb_locations.arrange(:order => :ancestry_depth),arr)
			arr.insert(0,["",I18n.t('none'),0])
			arr
		end

    ## Lookup Handling
    def translated_key(key)
      I18n.t("#{I18N_PREFIX_DS}#{key}")
    end
 	end

 def to_esv2_json
	 as_json(
		 root: false,
		 only: [:name, :account_id, :workspace_id, :created_at, :updated_at, :email, :contact_name, :phone],
		 methods: [:workspace_name, :workspace_status]
		 ).to_json
 end

 	def get_path
 		self.is_root? ? self.name : self.name + ", " + self.parent.name
 	end

 	#Commented Rails validates_uniqueness - Issue id => #1673
 	def validate_name
 		conditions = " name = ? and workspace_id = ?"
		bind_variables = [self[:name], self[:workspace_id]]
		edit_condition = " and id <> ?"
		if ancestry.blank?
			location_array = nil
			conditions << (new_record? ? " and %s " : " and (%s or ancestry = ? %s)" << edit_condition) % [" ancestry is ?", "or ancestry like ?"]
			bind_variables += (new_record? ? [location_array] : [location_array,self.id,"#{self.id}/%",self.id] )
		else
			location_array = self.ancestor_ids
			conditions << (new_record? ? " and (%s)" : " and (%s %s) %s") % ["ancestry = ? or id in (?)","or ancestry like ? or ancestry = ? ", edit_condition]
			bind_variables += ( new_record? ? [self.ancestry,location_array] : [self.ancestry,location_array,"#{self.ancestry}/#{self.id}/%","#{self.ancestry}/#{self.id}",self.id] )
		end

		if account.cmdb_locations.where([conditions, *bind_variables]).first
			errors.add(:name, I18n.t('cmdb.location.name_exists'), code: :duplicate_value)
			throw(:abort)
		end
 	end

	def address_attributes=(addr_attributes)
		unless self.address
			self.build_address(addr_attributes)
		else
			self.address.update(addr_attributes)
		end
	end

	def belongs_to?(location_id)
		self.path_ids.include?(location_id.to_i)
	end

	def parse_model_changes _changes
		return {} unless _changes
    	_changes.keys.each do |key|
	      case key
	      when :name, :ancestry, :ancestry_depth
	        _changes[key] = [DONT_CARE_VALUE, _changes[key]]
	      end
    	end
   		_changes
	end

	# Sandbox Sync related callbacks starts here
  def trigger_sb_post_create_callbacks
  end

  def trigger_sb_post_update_callbacks
    check_and_update_indices
  end

  def trigger_sb_pre_delete_callbacks
		check_for_associated_users
		nullify_dependencies(true)
	end

  def trigger_sb_post_delete_callbacks
    trigger_sb_central_changes
    check_and_manual_publish_to_rmq
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end
	# Sandbox Sync related callbacks ends here

	def collect_properties_v2(options = {})
		params = super(options)
		# added for auditlog global filter in workspaces
		params[:central_properties][:workspace_filter] ||= workspace_id
		params
	end

	def update_users_association_es
		users.each do |u|
			u.update_association_es
		end
	end

	def check_for_associated_cis
		return unless account.features_included?(:cmdb) && account.config_items.exists?(location_id: subtree_ids)
		errors.add(:base, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('cmdb.location.delete_error_msg'), location_name: name))
		throw(:abort)
	end

	def check_for_associated_buildings
		return unless Itam::Building.locations_present?(subtree_ids)
		errors.add(:base, I18n.t('cmdb.location.delete_error_for_associated_buildings', location_name: name))
		throw(:abort)
	end

	# aborting the delete if location is primary location of any client
	def check_for_primary_location
		workspace = account.workspaces_from_cache.find_by(display_id: workspace_id.to_i)
		prim_location_id = workspace.workspace_strategy.meta_data['location_id'] if workspace&.workspace_strategy
		return unless prim_location_id == id
		errors.add(:base, I18n.t('cmdb.location.delete_error_msg', location_name: name))
		throw(:abort)
	end

  def validate_workspace_id
		workspace = account.workspaces_from_cache_by_display_ids[workspace_id.to_i]
    return if workspace && WorkspaceStrategies::Visible.new(module_type: :cmdb_locations, workspace: workspace).call
    errors.add(:client, I18n.t('cmdb.import.errors.invalid_workspace'))
    throw(:abort)
	end

	def mark_location_as_primary
		workspace.workspace_strategy.meta_data = ({ location_id: id })
		workspace.workspace_strategy.save!
	end

  def workspace_name
		workspace_id ? Account.current.workspaces_from_cache.find_by(display_id: workspace_id)&.name : nil
  end

  def workspace_status
		workspace_id ? Account.current.workspaces_from_cache.find_by(display_id: workspace_id)&.state : nil
  end

 	# Overridden method
  def self.lookup_choices_for(search_string, conditions, persona, include_workspace = false)
    results = super(search_string, conditions, persona, include_workspace)
    return results unless include_workspace
    results.each do |result|
    	workspace_id = result.delete(:workspace_id)
      result[:workspace] = build_workspace_object(workspace_id)
    end
    results
  end

	private

	def push_to_central_v2?
		# To fix this accuracy FS-219098 issue.
		# Added updated_by_previously_changed? inorder to push updated_at when only address is updated.
		@model_changes.present? || updated_by_previously_changed? || central_v2_operation.eql?(:destroy)
	end

  def nullify_dependencies(is_sandbox = false)
    users.update_all_in_batches({ location_id: nil }, nil, { exec_method_name: { push_to_central_v2: nil }})
    config_items.update_all_in_batches({ location_id: nil }, nil, { exec_method_name: { push_to_central_v2: nil }})
    probes.update_all_in_batches({ location_id: nil })
    address.destroy if is_sandbox && address
	Account.current.requested_catalog_items.where(location_id: id).update_all_in_batches({ location_id: nil }, nil, { exec_method_name: { push_to_central_v2: nil }})
  end

	def check_ancestry_depth
		if depth > 4
			errors.add(:parent_id, I18n.t('cmdb.depth_limit_err_for_loc'))
			throw(:abort)
		end
	end

	def check_and_update_indices
		update_ci_es_indices self if model_changes.include?(:name)
	end

	def check_for_associated_users
		@associated_user_ids =  User.select("id").where({:location_id => self.id}).pluck(:id)
	end

	def check_and_manual_publish_to_rmq
		if @associated_user_ids.present?
			publish_to_rabbitmq('location_user','update',{:associated_user_ids => @associated_user_ids})
		end
	end

	def name_or_ancestry_changed?
		name_changed? || ancestry_changed?
	end

	def validate_parent_update
		if has_children?
			errors.add(:base, I18n.t("cmdb.location.parent_update_failure"))
			throw(:abort)
		end
	end

	def config_module_type
		:LocationConfiguration
	end

	def check_ancestry_changed?
		return false if skip_ancestry_check
		ancestry_changed?
	end

	def update_users_association_es?
		Search::Association::Location.update_association?(self)
	end
	alias_method :update_association_es?, :update_users_association_es?

  def custom_write_params
  	@custom_write_params ||= Search::Association::Location.fetch_custom_write_params(self)
	end
end
