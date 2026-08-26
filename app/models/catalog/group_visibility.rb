class Catalog::GroupVisibility < ApplicationRecord
  include ::SearchConcerns::EsIndex
  include ::InstanceManagementConcerns::SandboxConcern
	self.table_name = "catalog_group_visibilities"

	belongs_to_account
	belongs_to :group, class_name: 'Group'
	belongs_to :item, :class_name => "Catalog::Item"
	belongs_to :category, :class_name => "Catalog::Category"
	# validates_uniqueness_of :group_id, :scope => [:account_id, :item_id]

	before_save :set_category_id
	after_destroy :update_item

 	before_commit :generate_uuid
	delegate :update_es_index, :to => :item, :allow_nil => true
	# TODO : CLEANUP, this needs to be removed once the search central migration is complete. Refer FR: FS-199031
	after_commit :push_to_central_v2

  GROUP_TYPE = {
  	requester_group: 1,
  	agent_group: 2,
  	agent_workspace: 3
  }
	handle_sandbox_operation parent_module: 'catalog/item', parent_column: :item_id

	def set_category_id
		self.category_id = self.item.category_id
	end

	# to update corresponding items group_visibility visible to all users when a requester group is destroyed
	def update_item
    return if item.deleted || item.destroyed?

    if group_type == GROUP_TYPE[:requester_group]
      if item.group_visibility != Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters] && item.requester_group_visibilities.empty?
        item.update(group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters])
      end
    else
    	is_empty_agent_groups =
    		item.agent_group_visibility == WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level] &&
    		item.agent_group_visibilities.empty?

    	is_empty_agent_ws =
    		item.agent_group_visibility == WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level] &&
    		item.agent_workspace_visibilities.empty?
    end
  end

  def push_to_central_v2
  	item.safe_send(:push_to_central_v2)
  end

  def generate_uuid
  	item.event_uuid ||= generate_event_id
  end
end
