# frozen_string_literal: true

# Commenting it out since this is unused as workspace id is necessary to display the schedule

# account = Account.current

# schedule = Itil::Schedule.seed(:account_id,:name) do |s|
# 	s.account_id = account.id
# 	s.name = "MSSQL Server Disk Space Checking"
# 	s.status = Itil::ScheduleConstants::STATUS_KEYS_BY_TOKEN[:on_hold]
# 	s.frequency = Itil::ScheduleConstants::FREQUENCY_KEYS_BY_TOKEN[:monthly]
# 	s.user = account.all_users.find_by(user_role: User::USER_TYPE_CODE[:system_user])
# 	s.period_attributes = {
# 		schedule_data: {
# 			on_date: "1",
# 			start_date: '29 Apr, 2025',
# 			every: "1",
# 			hour: "12",
# 			min: "00",
# 			months: ["february"],
# 			schedule_ends: "2",
# 			monthly_schedule_type: "specific_day",
# 			one_time_schedule_date: "",
# 			hour: '00',
# 			min: '00',
# 			schedule_ends: '2',
# 			one_time_schedule_date: ''
# 		}
# 	}
# 	s.handler_attributes = {
# 		handler_data: {
# 			helpdesk_ticket: {
# 				email: Helpdesk::EMAIL[:default_requester_email],
# 				requester_id: "",
# 				subject: "Please Check MSSQL Server Disk Space",
# 				ticket_type: "Incident",
# 				source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal],
# 				status: ::Ticket::TicketField::TicketStatus::OPEN,
# 				priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:low],
# 				group_id: "",
# 				responder_id: "",
# 				department_id: ""
# 			},
# 			cc_emails: ""
# 		},
#  	description_html: "<p dir=\"ltr\" style=\"color: rgb(34,34,34); font-family: arial,sans-serif;\"><span style=\"font-size: 15px; font-family: Arial; color: rgb(0,0,0); background-color: transparent;\">Please check MSSQL Server Disk space and report to Database team if the the disk space exceeds 80%</span></p><p><br style=\"color: rgb(34,34,34); font-family: arial,sans-serif; font-size: 13.333333969116211px;\"><span style=\"font-size: 15px; font-family: Arial; color: rgb(0,0,0); background-color: transparent;\"></span></p>"
# 	}
# end
