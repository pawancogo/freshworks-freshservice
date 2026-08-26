class Itil::RequesterAccess < ApplicationRecord
	self.table_name = "requester_accesses"
	self.primary_key = :id

  include ::UtilityConcerns::CentralService

	PERMISSIBLE_KEYS_BY_TOKEN = {
		requester_group: 1,
		department: 2,
    workspace: 3
	}

	PERMISSIBLE_NAMES_BY_TOKEN = Hash[PERMISSIBLE_KEYS_BY_TOKEN.map { |key, value| [value, key.to_s.titleize] }]
	
	belongs_to_account
	belongs_to :access, class_name: 'Helpdesk::Access'

	belongs_to :department, class_name: 'Itil::Department', foreign_key: :permissible_id
	
	belongs_to :requester_groups, class_name: 'Itil::RequesterGroup', foreign_key: :permissible_id
  belongs_to :workspace, class_name: 'Workspace', foreign_key: :permissible_id, primary_key: :display_id

	central_publishable central_target: :requester_access, blueprint: Itil::RequesterAccessBlueprint

	def permissible_type_name
		PERMISSIBLE_NAMES_BY_TOKEN[permissible_type]
	end
end