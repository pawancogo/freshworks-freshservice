module Mobile::Actions::TimeSheet

	JSON_OPTIONS = {
		:only => [:executed_at, :time_spent, :billable, :note, :id, :user_id],
		:methods => [:agent_name]
	}

	TIME_SHEET_DETAIL_OPTIONS = {
		:only => [:executed_at, :billable, :note, :id, :timer_running, :start_time],
		:include => {
			:user => {
			  :only => [:name,:id],
			  :methods => [:avatar_url]
			},	              
		},
		:root => :time_entry	 
	}
	
	def to_mob_json(options = {})
		options.merge!(JSON_OPTIONS)
		as_json(JSON_OPTIONS,false)
	end

	def to_mob_json_detail(options = {})
		options.merge!(JSON_OPTIONS)
		result =  as_json(TIME_SHEET_DETAIL_OPTIONS, false)
		result[:time_entry][:timespent] = self.hours
		result[:time_entry][:custom_field] = custom_field
		result
	end


end