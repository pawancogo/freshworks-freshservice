module Itil::LifecycleCreationUtils

	include Itil::ChangeConstants

	def self.create_state_flow(params, user, workspace_id = nil)
		stateflow = StateMachine::StateFlow.seed(:account_id, :name, :workspace_id) do |stateflow|
			stateflow.name = params[:name]
			stateflow.description = params[:description]
			stateflow.account_id = Account.current.id
			stateflow.condition_data = params[:condition_data]
			stateflow.status = params[:status]
			stateflow.state_list = params[:state_list]
			stateflow.last_updated_user_id = user.id if user
			stateflow.workspace_id = workspace_id if workspace_id.present?
		end
		stateflow
	end

	def self.create_state_transitions(state_flow, params, field_info)
		state_transition = StateMachine::StateTransition.seed(:account_id, :state_flow_id, :from_state, :to_state) do |state_transition|
			state_transition.account_id = Account.current.id
			state_transition.state_flow_id = state_flow.id
			state_transition.from_state = params[:from_state]
			state_transition.to_state = params[:to_state]
			state_transition.entry_criteria = get_transformed_criteria(params[:entry_criteria], field_info) if field_info.present?
		end
		state_transition
	end

	def self.get_transformed_criteria(criteria, field_info)
		transformed = []
		criteria.each do |hash|
			transformed << hash and next unless hash.key?(:fields)
			fields_hash = {}
			data = hash[:fields]
			data.each do |k, v|
				id = field_info[k.to_sym]
				fields_hash[id] = v
			end
			transformed << {:fields => fields_hash}
		end
		transformed
	end

	def self.fetch_field_info
		field_info = {}
		Workspace.current.change_fields_from_cache.each do |field|
			field_info[field.name.to_sym] = field.id
		end
		field_info
	end

	def self.get_state_flow(name, id)
		{
			:name => "#{name}",
			:description => "Default lifecycle for #{name} change",
			:condition_data => [
					{ :name => CHANGE_TYPE, :value => id, :operator => :is }
			],
			:status => StateMachine::StateFlow::STATES[:active],
			:state_list => [OPEN,PLANNING,APPROVAL,PENDING_RELEASE,PENDING_REVIEW,CLOSED]
		}
	end

  def self.get_transitions
		[
				{
						:from_state => OPEN,
						:to_state => PLANNING
				},
				{
						:from_state => PLANNING,
						:to_state => APPROVAL
				},
				{
						:from_state => APPROVAL,
						:to_state => PENDING_RELEASE
				},
				{
						:from_state => PENDING_RELEASE,
						:to_state => PENDING_REVIEW
				},
				{
						:from_state => PENDING_REVIEW,
						:to_state => CLOSED
				}
		]
	end

end