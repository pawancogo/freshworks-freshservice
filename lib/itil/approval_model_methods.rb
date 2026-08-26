module Itil::ApprovalModelMethods
	include Itil::ApprovalReminderMethods

	def self.included(base)
		base.class_eval do
			after_save :check_approval_reminders, if: :saved_change_to_approval_status?
		end
	end

end
