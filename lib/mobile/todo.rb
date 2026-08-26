class Mobile::Todo
	include Mobile::Constants

	def initialize(date, type = :day_todo, account = Account.current, user = User.current)
		raise ArgumentError.new("TODO not implemented for #{type}") unless TODO_TYPES.include?(type) 
		@account = account
		@user = user
		@type = type
		if type == :day_todo
			@start = date.beginning_of_day.utc
			@end = date.end_of_day.utc
		else
			@start = START_DATE.to_datetime.utc
			@end = date.utc
		end	
	end

	#Ticket Methods
	def get_tickets_by_due_date		
		@account.tickets.visible.where(todo_ticket_conditions)
			.includes([:ticket_states, :ticket_status, :requester, :responder])
			.order("due_by ASC").limit(20)
	end

	def get_tickets_by_due_date_count
		return @account.tickets.visible.where(todo_ticket_conditions).count
	end 

	#Changes Methods
	#check if itil_module_status is required
	#Later, this will be moved to es call like tickets
	def get_changes_by_end_date
		@account.itil_changes.unresolved.visible.where(todo_change_conditions)
			.includes([:itil_module_status, :requester]).order("planned_end_date ASC").limit(20)
	end


	def get_changes_by_end_date_count
		return @account.itil_changes.unresolved.visible.where(todo_change_conditions).count
	end

	#Tasks Methods
	def get_tasks_by_due_date
		taskable_types = ["Helpdesk::Ticket"]
		taskable_types.push("Itil::Change") if view_changes_privilege?
		@account.itil_tasks.by_module(taskable_types).my_tasks(@user).where(todo_task_conditions(taskable_types))
			.includes([:user, :owner]).limit(20)
	end


	def get_tasks_by_due_date_count
		taskable_types = ["Helpdesk::Ticket"]
		taskable_types.push("Itil::Change") if view_changes_privilege?
		return @account.itil_tasks.by_module(taskable_types).my_tasks(@user).where(todo_task_conditions(taskable_types)).count
	end

	def search_in_es(count,statuses)
		page = 1
		per_page = 20
		account_id = @account.id
		inclusions = count ? [] : [:requester,:responder,:ticket_states, :ticket_status]
		params = { 
			account_id: account_id,
			request_id: UUIDTools::UUID.timestamp_create.hexdigest,
			ticket_responder_id: @user.id,
			ticket_status: statuses,
			ticket_due_by_start: @start,
			ticket_due_by_end: @end,
			size: per_page,
			offset: 0,
			sort_by: :due_by, 
			sort_direction: 'asc',
			from: 0
		}
		Search::V2::QueryHandler.new({
			account_id:   account_id,
			context:      'mobile_ticket_search',
			exact_match:  false,
			es_models:    { 'ticket' => { model: 'Helpdesk::Ticket', associations: inclusions } },
			current_page: page,
			offset:       per_page * (page.to_i - 1),
			types:        ['ticket'],
			es_params:    params
		}).query_results
	end

	#Ticket ES
	def get_estickets_by_due_date(count_enabled = false)
		statuses = @account.onhold_and_closed_statuses_from_cache
		begin
			results = search_in_es(count_enabled,statuses)
			results = count_enabled ? (results.blank? ? 0 : results.total) : results
		rescue => e
			NewRelic::Agent.notice_error(e)
			results = count_enabled ? get_tickets_by_due_date_count : get_tickets_by_due_date
		end
    	results
	end

	def view_changes_privilege?
		@account.features_included?(:itil_modules) and @user.privilege?(:view_changes)
	end

	def todo_ticket_conditions
		["responder_id = ? AND due_by between ? and ? and status not in (?)",
			@user.id, @start, @end, @account.onhold_and_closed_statuses_from_cache]
	end

	def todo_change_conditions
		["owner_id = ? AND planned_end_date between ? and ?",@user.id, @start, @end]
	end

	def todo_task_conditions(taskable_types)
        status_query = 	taskable_types.map do |mod|
                            "(status in ( #{Task::Status.fetch_active_and_ola_enabled_status_ids(mod.demodulize.downcase).join(',')} ) AND taskable_type in ('#{mod}'))"
                            end.join(' or ')
        due_date_query = ActiveRecord::Base.send(:sanitize_sql_array, ['due_date between ? and ?', @start, @end] )
        ["(#{status_query}) AND #{due_date_query}"]
	end

end