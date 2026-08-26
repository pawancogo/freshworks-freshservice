class Itil::RequesterGroupMapping < ApplicationRecord
	include ::UtilityConcerns::CentralService

	self.table_name = "itil_requester_group_mappings"
	self.primary_key = :id

	belongs_to_account
	belongs_to :requester_group, :class_name => "Itil::RequesterGroup", :foreign_key => :group_id
	belongs_to :requester, :class_name => "User"

  handle_record_not_unique(index: "index_itil_requester_group_mapping_on_account_group_user",
    message: { base: "User is already a part of this requester group." })

	# requester_group_id and requester_group_name is added to keep the info of associated group, when the group is deleted and subsequently needs to delete mappings.
	attr_accessor :requester_group_id, :requester_group_name

	delegate :update_es_index, to: :requester, allow_nil: true
	validate_for_account :validate_member_workspace_id, mode: :msp, on: :create
	after_commit :handle_dependencies, on: [:create, :destroy]
	central_publishable central_target: :requester_group_mapping, blueprint: Itil::RequesterGroupMappingBlueprint, on: %i[create destroy]

	after_commit :update_user_association_es, on: [:create, :destroy]
	after_commit :clear_requester_group_members_count_cache, on: [:create, :update, :destroy]

	after_commit :clear_requester_user_acl_cache, on: [:create, :destroy]

	def update_user_association_es
		requester.update_association_es
	end

	def push_to_central_v2
		super # for requester_group payload
		# for users to update audit logs
		return unless user_payload_push_to_central?
		# user payload push with hypertail_requster_exceptional_accept on convert to agent request, user will be convert to agent before destroying req groups.
		params = requester.collect_properties_v2({ hypertail_requster_exceptional_accept: true })
		params[:central_changes][:model_changes] = requester_group_changes
		generate_event_id # Platforms will ignore (Considering as duplicate) if the event_id is not unique. So, generating a new uuid for user
		super(params) # for user payload
	end

	def membership_operation
		if transaction_include_any_action?([:create])
			:add
		elsif transaction_include_any_action?([:update])
			:update
		else
			:remove
		end
	end

	def requester_group_changes
		# in future, if changes need to be send for requester group, we can modify this method, same as agent group method
		{
			requester_groups: {
				membership_operation => [{
					id: requester_group&.id || requester_group_id,
					name: requester_group&.name || requester_group_name }
				]
			}
		}
	end

	def user_payload_push_to_central?
		# push user - requester_group disassociated logs if user is not forgotten
		return ((transaction_include_any_action?([:create]) || transaction_include_any_action?([:destroy])) && requester.delta) ? true : false
	end

  def handle_dependencies
    requester.event_uuid = event_uuid.presence || generate_event_id
    update_es_index
  end

	private

	def clear_requester_group_members_count_cache
		return if transaction_include_any_action?([:update]) && !saved_change_to_group_id?

		requester_group.clear_members_count_cache if requester_group.present?
		return unless saved_change_to_group_id?

		old_group_id, = saved_change_to_group_id
		Itil::RequesterGroup.find_by(id: old_group_id, account_id: account_id)&.clear_members_count_cache if old_group_id.present?
	end

	def validate_member_workspace_id
		return if requester_group.workspace.global_workspace?

		errors.add(:base, I18n.t('itil.requester_groups.workspace_user_not_found')) unless requester.workspace_users.where(workspace_id: requester_group.workspace_id).exists?
	end

	def clear_requester_user_acl_cache
		requester.clear_user_acl_properties_cache
	end
end
