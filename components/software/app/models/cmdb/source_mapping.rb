# frozen_string_literal: true
class Cmdb::SourceMapping < ApplicationRecord
	include ::UtilityConcerns::CentralService

	self.table_name = "cmdb_source_mappings"
	self.primary_key = :id

	ITEM_TYPES = {
		application: 1, # Cmdb::Application
		application_user: 2, # Cmdb::ApplicationUser
		config_item: 3 # Cmdb::ConfigItem
	}

	belongs_to_account

	# application and application_user belongs_to will not work when directly called from a SourceMapping object. 
	# This will be used when calling application user from application or vice-versa.
	belongs_to :application, -> { 
			where(cmdb_source_mappings: { item_type: ITEM_TYPES[:application] })
		}, class_name: "Cmdb::Application", foreign_key: :item_id

	belongs_to :application_user, -> {
			where(cmdb_source_mappings: { item_type: ITEM_TYPES[:application_user] })
		}, class_name: "Cmdb::ApplicationUser", foreign_key: :item_id

	belongs_to :cmdb_config_item, -> {
		where(cmdb_source_mappings: { item_type: ITEM_TYPES[:config_item] })
	}, class_name: "Cmdb::ConfigItem", foreign_key: :item_id
		
	belongs_to :application_source, class_name: "Cmdb::ApplicationSource", foreign_key: :source_id, primary_key: :choice_id

	belongs_to :application_user_source, class_name: "Cmdb::ApplicationUserSource", foreign_key: :source_id, primary_key: :choice_id

	belongs_to :config_item_source, class_name: "Cmdb::ConfigItemSource", foreign_key: :source_id, primary_key: :choice_id

	validates_presence_of :item_id, :source_id

	handle_record_not_unique(index: "index_cmdb_source_mappings_on_acc_id_item_type_item_id_src_id", message: {
		base: I18n.t("cmdb.applications.errors.source_mapping_present")
	})

	central_publishable central_target: :cmdb_source_mapping, blueprint: Asset::SourceMappingBlueprint

end