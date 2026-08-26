class Helpdesk::GroupAccess < ApplicationRecord
	self.table_name = "group_accesses"
	self.primary_key = :id
	include ::UtilityConcerns::CentralService
	belongs_to_account
	belongs_to :access, class_name: 'Helpdesk::Access'
	belongs_to :group

	central_publishable central_target: :group_access, blueprint: Helpdesk::GroupAccessBlueprint
end