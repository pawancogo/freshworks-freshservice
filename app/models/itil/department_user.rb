class Itil::DepartmentUser < ApplicationRecord
	include ::UtilityConcerns::CentralService
	self.table_name = 'itil_department_users'

	include ::InstanceManagementConcerns::SandboxConcern
	belongs_to_account
	belongs_to :department, :class_name => 'Itil::Department'
	belongs_to :user

	handle_record_not_unique(index: "index_itil_department_users_on_account_id_department_id_user_id", 
		message: { base: "User is already a part of department." })

	delegate :update_es_index, :to => :user, :allow_nil => true
	after_commit :handle_dependencies, on: [:create, :destroy]
	# Fix the multiple user document update - Tholkappiyan

	after_commit :filter_req_gp_events, on: :create
 
	after_destroy :filter_req_gp_events

	handle_sandbox_operation parent_module: 'itil/department', parent_column: :department_id
	central_publishable central_target: :department_user, blueprint: Itil::DepartmentUserBlueprint

	after_commit :update_user_association_es, on: [:create, :destroy]

	after_commit :clear_user_acl_cache, on: [:create, :destroy]

	after_commit :update_dependency_im_configuration

	def update_user_association_es
		user.update_application_user
		user.update_association_es
  	end

	attr_accessor :department_destroyed, :skip_user_push_to_central

	def push_to_central_v2(params = collect_properties_v2)
		super # for department_user payload
		return unless user_payload_push_to_central?
		# for users to update audit logs
		params = user.agent? ? user.agent.collect_properties_v2 : user.collect_properties_v2
		params[:central_changes][:model_changes] = department_user_changes
		generate_event_id # Platforms will ignore (Considering as duplicate) if the event_id is not unique. So, generating a new uuid for user
		super(params) # for user payload
	end

	private

	# update esv2 index when user is added as a member to the department
	def handle_dependencies
		update_es_index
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

	def department_user_changes
		# in future, if changes need to be send for Department payload, we can modify this method, refer agent_group_changes from agent_group.rb model
		{
			department: {
				membership_operation => [{
					id: department.id,
					name: department.name }
				]
			}
		}
	end

	def user_payload_push_to_central?
		# Skip audit log push to central in case of new requester with department_user
		# Skip audit log push to central in case of new requester with department_user
		return ((transaction_include_any_action?([:create]) || transaction_include_any_action?([:destroy])) && !skip_user_push_to_central) ? true : false
	end
	
	def filter_req_gp_events
		return if self.user.agent? || self.user.deleted? || self.user.system_user? || ( self.department_destroyed.presence | false )
		#  Delay has been added to avoid race when multiple AddRequesterToGroups jobs are added to same user during create and update
		SidekiqWorker.enqueue_in(1.second, Workers::AddRequesterToGroups, { id: user_id,
  							account_id: account_id, source: :itil_user_update, action: :remove_and_add})
	end

    def update_dependency_im_configuration
      return if user.blank? || user.deleted?
      user.safe_send(:can_populate_configuration?) && user.populate_configuration(true)
      ag = user.agent
      return if ag.blank?
      ag.safe_send(:can_populate_configuration?) && ag.populate_configuration(true)
    end

    def clear_user_acl_cache
      user.clear_user_acl_properties_cache
    end
end
