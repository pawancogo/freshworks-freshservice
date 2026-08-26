class ScheduleType::Handlers::Ticket
	include ParserUtil
	attr_accessor :schedule, :account, :workspace
	def initialize(schedule)
		@schedule = schedule
		@account = schedule.account
		@workspace = schedule.workspace
	end

	def perform
		begin
			@handler = schedule.handler
			@handler = check_custom_fields(@handler)
			@handler = check_cmdb_attributes(@handler)
			ticket = account.tickets.build(@handler.handler_data[:helpdesk_ticket])
			ticket.ticket_body_attributes = {description_html: @handler[:description_html]}
			cc_emails = fetch_valid_emails(@handler.handler_data[:cc_emails])
			ticket.cc_email = {cc_emails: cc_emails, fwd_emails: [], reply_cc: cc_emails, tkt_cc: cc_emails}
			ticket.workspace_id = schedule.workspace_id if schedule.workspace_id.present?
			return false unless perform_validation(ticket)

		  ticket.save_ticket!
		  Helpdesk::TicketNotifier.send_with_sidekiq(:send_cc_email, ticket , {cc_emails: cc_emails}) unless cc_emails.blank?
		  @handler.handler_data[:helpdesk_ticket][:requester_id] = ticket.requester_id
		  @handler.save!
		rescue => e
			Rails.logger.error "Error while Processing Scheduled Ticket Creation. For Scheduler Id: #{@schedule.id} Schedule-Handler Id: #{schedule.handler.id} Account Id: #{@account.id}"
			error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
			Rails.logger.error "Scheduler Exception While Creating Ticket Acc Id: #{@account.id} Handler Id #{schedule.handler.id} \n#{error_msg}"
			NewRelic::Agent.notice_error(e, {description: "Error creating ticket from Scheduler account id - #{@account.id}\nError Message - #{error_msg}"})
		end
	end

	private

	def perform_validation(ticket)
		validator = Ticket::ScheduleTicketDelegator.new(ticket, workspace, @schedule, @handler.handler_data)
		return true if validator.valid?

		Rails.logger.error "Validation failed for scheduled ticket creation. Account:#{@account.id} Schedule Id: #{@schedule.id}, Errors: #{validator.errors.full_messages.join(', ')}"
		false
	end

	def check_custom_fields(handler)
		ticket_custom_fields = workspace.all_ticket_custom_fields.map(&:name)
		if (handler.handler_data[:helpdesk_ticket][:custom_field])
			(handler.handler_data[:helpdesk_ticket][:custom_field].keys).each do |schedule_custom_field|
				custom_field_key = schedule_custom_field.ends_with?("_date") ? schedule_custom_field.chomp("_date") : (schedule_custom_field.ends_with?("_time") ? schedule_custom_field.chomp("_time") : schedule_custom_field)
				unless ticket_custom_fields.include?custom_field_key
					handler.handler_data[:helpdesk_ticket][:custom_field].except!(schedule_custom_field.to_sym)
					if handler.handler_data[:helpdesk_ticket][:custom_field].blank?
						handler.handler_data[:helpdesk_ticket].except!(:custom_field)
					end
				end
			end
		end
		handler
	end

	def check_cmdb_attributes(handler)
		if (handler.handler_data[:helpdesk_ticket][:cmdb_requests_attributes])
			Sharding.run_on_replica do
				attached_visible_ci = account.config_items.active.
						where(id: handler.handler_data[:helpdesk_ticket][:cmdb_requests_attributes][:item_ids].split(",").map(&:to_i))
				handler.handler_data[:helpdesk_ticket].except!(:cmdb_requests_attributes) if attached_visible_ci.blank?
			end
		end
		handler
	end
end
