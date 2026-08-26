class Itil::RequesterGroup < ApplicationRecord
	self.table_name = "itil_requester_groups"
	self.primary_key = :id

	include Itil::SaveModelChanges
	include Itil::RequesterGroupsHelper
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService
	include LookupFields::ActsAs::Datasource
  include Cache::Memcache::RequesterGroup

	handle_record_not_unique(index: "index_itil_req_groups_on_acc_ws_name", message: { name: :taken })
	
	xss_sanitize only: [:name, :description], plain_sanitizer: [:name, :description]

	belongs_to_account
	belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id, inverse_of: :requester_groups

	has_many :requester_group_mappings, class_name: "Itil::RequesterGroupMapping", foreign_key: :group_id, dependent: nil, inverse_of: :requester_group
	has_many :requesters,-> { order 'users.name ASC, users.string_uc02 ASC' },  through: :requester_group_mappings, class_name: "User"#, source: :requester

	has_many :catalog_items_mapping, -> { where(catalog_group_visibilities: { group_type: Catalog::GroupVisibility::GROUP_TYPE[:requester_group] }) } , class_name: "Catalog::GroupVisibility", foreign_key: :group_id, dependent: :destroy

  has_many :requester_accesses, -> {
    where(requester_accesses: { permissible_type: Itil::RequesterAccess::PERMISSIBLE_KEYS_BY_TOKEN[:requester_group] })
  }, class_name: 'Itil::RequesterAccess', foreign_key: :permissible_id
  has_many :accesses, through: :requester_accesses, before_remove: :remove_associated_accesses, dependent: :destroy

	validates_presence_of :name

	serialize :filter_data

	before_save :nullify_filter_data_on_manual_addition, :sanitize_filter_data

	after_commit :filter_gp_events, on: [:create, :update]
	after_commit :delete_requester_group_mappings, on: [:destroy]
	handle_sandbox_operation
	populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

	central_publishable central_target: :requester_group, blueprint: Itil::RequesterGroupBlueprint, on: %i[create update destroy]
	acts_as_datasource

	accepts_nested_attributes_for :requester_group_mappings, allow_destroy: true # TODO: constract mappings inside model

	scope :order_by_name, -> { order(:name) }
	alias_attribute :title, :name

	nilify_blanks only: [:description]

	def matches(evaluate_on)
		return false if filter_data[:filters].blank?
		return send("#{self.filter_data[:match_type]}_conditions", evaluate_on)
	end

	#Fetching requester groups(id,name) as single MySQL object,instead of individual Active Record object.
	def self.get_requester_groups(account)
		ActiveRecord::Base.connection.execute("select id, name from itil_requester_groups where account_id = #{account.id}")
	end

    # Sandbox Sync related callbacks starts here
    def trigger_sb_post_callbacks # create and update
        filter_gp_events
    end

	def collect_properties_v2(options = {})
		params = super(options)
		# added for auditlog global filter in workspaces
		params[:central_properties][:workspace_filter] ||= workspace_id
		params
	end

	## Lookup Handling - For Assets - Begin
	def self.translated_key(key)
		datasource_prefix = LookupFields::Constants::I18N_PREFIX_DS
		i18n_key = Account.current.msp_enabled? ? "#{datasource_prefix}#{key}_msp" : "#{datasource_prefix}#{key}"
		I18n.t(i18n_key)
	end
	## Lookup Handling - For Assets - End

	private

	def remove_associated_accesses(access)
		access.delete unless access.requester_group_accesses.size > 1
	end

	def all_conditions(evaluate_on)
		self.filter_data[:filters].each do |condition_hash|
			parse_filter_value(condition_hash)
			condition = RuleEngine::Condition.new(condition_hash)
			return false unless condition.matches(evaluate_on)
		end
		true
	end

	def any_conditions(evaluate_on)
		self.filter_data[:filters].each do |condition_hash|
			parse_filter_value(condition_hash)
			condition = RuleEngine::Condition.new(condition_hash)
			return true if condition.matches(evaluate_on)
		end
		false
	end

	def nullify_filter_data_on_manual_addition
		self.filter_data = nil if manual_addition
	end

	def filter_gp_events
		unless self.manual_addition || @model_changes.exclude?(:filter_data)
			action = @model_changes.include?(:created_at) ? :add : :remove_and_add
			SidekiqWorker.enqueue(Workers::AddRequesterToGroups, { :id => self.id, :account_id => self.account_id, :source => :requester_group_update, :action => action })
		end
	end

	def parse_filter_value(condition_hash)
		condition_hash.symbolize_keys!
		sanitize_rq_filter(condition_hash)
	end

	def sanitize_filter_data
		return if manual_addition
		filter_data[:filters].each do |condition_hash|
			next unless condition_hash["name"]&.start_with?('cf_') && %w(includes_any does_not_include).include?(condition_hash["operator"])
			condition_hash["value"]&.map! { |value| RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value).try(:gsub, '&amp;', '&')) } if condition_hash["value"].present?
		end
	end

	def delete_requester_group_mappings
		SidekiqWorker.enqueue(DeleteRequesterGroupMapping, { group_id: id, group_name: name })
	end

	def config_module_type
		:RequesterGroupConfiguration
	end

=begin
  - The `should_hypertrail_consume?` method checks if the action is an update and if the filter conditions are blank.
  - Possible filter conditions for a requester group:
      "filter_data": [null, {
        "match_type": "all",
        "filters": []
      }]
  - This condition appears in the update payload even if the member addition method is manual.
  - Such updates are redundant and can be ignored.
=end
	def should_hypertrail_consume?(action, model_changes)
		return false if action == :update && ( model_changes.size == 0 || ( model_changes.size == 1 && model_changes[:filter_data][0].blank? && model_changes[:filter_data][1].dig("filters").blank? ) )
		true
	end
end
