class Cmdb::CiTypeFieldValues < ApplicationRecord
    include ::InstanceManagementConcerns::SandboxConcern
    include ::InstanceManagementConcerns::ApiNameGenerator
    include ::InstanceManagement::ConfigurationConcern

		self.table_name = "cmdb_ci_type_field_values"

		belongs_to_account
		belongs_to :ci_type_field, class_name: "Cmdb::CiTypeField" 

		acts_as_list scope: [:account_id, :ci_type_field_id]

		validates_length_of :name, in: 1..50
		validates_presence_of :name 
		validates_uniqueness_of :name, scope: [:account_id, :ci_type_field_id], case_sensitive: false 

		scope :visible, -> { where(deleted: false) }

		skip_callback :create, :before, :add_to_list_bottom, raise: false

  after_commit :clear_cache

		scope :order_by_position, -> { order(:position) }

		handle_sandbox_operation parent_module: 'cmdb/ci_type_field', parent_column: :ci_type_field_id
		populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

		alias_attribute :configuration_label, :name

		def self.translate_state_name(state, state_hash)
			state.is_default ? I18n.t("ci_type_fields.asset_state.#{state_hash[state.name]}") : state.name
		end

		def self.fetch_ci_asset_states(account, config_item=nil)
			asset_state_id = config_item && config_item.cmdb_ci_level_0_field && config_item.cmdb_ci_level_0_field.send(Cmdb::CiLevel_0Field.asset_state_field)
			states = account.ci_asset_states.order_by_position.where(["deleted=false or state_id = ?", asset_state_id])
			states.map {|state| [(state.is_default ? translate_state_name(state,Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES) : state.name), state.state_id]}
		end

		private

    def clear_cache
      Account.current.clear_asset_states_from_cache
    end

		def configuration_id
      state_id || reload.state_id
    end

		def config_module_type
			:AssetStateConfiguration
		end
end
