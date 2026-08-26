class Itil::ScheduleHandler < ApplicationRecord
	self.table_name = "itil_schedule_handler"
	include FormatDates
	include DurationConcern
	
	belongs_to_account
	belongs_to :schedule, :class_name=>"Itil::Schedule"

	validate :date_validation
	validate :validate_planned_effort

	xss_sanitize  :only => [:description_html], :html_sanitize => [:description_html]
	serialize :handler_data
	
	def planned_start_date
		@planned_start_date ||= begin
      ticket_data = handler_data&.with_indifferent_access&.dig(:helpdesk_ticket)
			return nil unless ticket_data
			parse_date(ticket_data[:planned_start_date_date], ticket_data[:planned_start_date_time])
		end
	end

	def planned_end_date
		@planned_end_date ||= begin
			ticket_data = handler_data&.with_indifferent_access&.dig(:helpdesk_ticket)
			return nil unless ticket_data
			parse_date(ticket_data[:planned_end_date_date], ticket_data[:planned_end_date_time])
		end
	end

	def planned_effort_in_minutes
		@planned_effort_in_minutes ||= begin
			ticket_data = handler_data&.with_indifferent_access&.dig(:helpdesk_ticket)
			return nil unless ticket_data
			duration_to_minutes(ticket_data[:planned_effort])
		end
	end
end
