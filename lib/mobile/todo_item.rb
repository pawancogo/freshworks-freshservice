class Mobile::TodoItem

	attr_reader :item, :weight, :due_by

	OVERALL_WEIGHTAGE = {:ticket => 3, :service_request => 2, :task => 1, :change => 0}

	def initialize(item_type, item)
		@item_type = item_type
		@item = item
		@weight = calc_weight
	end

	def calc_weight
		send("#{@item_type}_weightage")
	end

	private

	def ticket_weightage
		type = @item.service_request? ? :service_request : :ticket
		@due_by = @item.due_by.to_i
		@item.priority +  @item.impact + OVERALL_WEIGHTAGE[type] + date_time_weightage(@item.due_by)
	end

	def change_weightage
		@due_by = @item.planned_end_date.to_i
		@item.priority +  @item.impact + OVERALL_WEIGHTAGE[:change] + date_time_weightage(@item.planned_end_date)
	end

	def task_weightage
		@due_by = @item.due_date.to_i
		OVERALL_WEIGHTAGE[:task] + date_time_weightage(@item.due_date)
	end

	def date_time_weightage(datetime)	
		(Time.zone.now.hour + 24 - datetime.hour)/3
	end
end
