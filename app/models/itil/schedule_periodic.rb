class Itil::SchedulePeriodic < ApplicationRecord
	self.table_name = "itil_schedule_periodics"
	belongs_to_account
	belongs_to :schedule, :class_name=>"Itil::Schedule"

	serialize :schedule_data

	validate :check_max_no_occurrences
	def check_max_no_occurrences
		if (self.schedule_data[:schedule_ends]== Itil::Schedule::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:max_no_of_occurrences])
			if self.max_no_of_occurrences.blank? 
				error.add(:max_no_of_occurrences, "Max number of occurrences is required") 
			end
		end
	end
end
