class Ticket::UpdateTicketStatesSidekiq < BaseWorker
	include Va::Observer::Util
	sidekiq_options queue: :update_ticket_states_queue
   
	def perform(args)
		begin
			account = Account.current
			User.current = account.users.find_by(id: args[:current_user_id] || args[:observer_doer_id]) # added for observer in freshservice
			note = Helpdesk::Note.find args[:id]
			note.save_response_time unless note.private? || args[:skip_response_calc]
			Thread.current[:observer_type] = args[:observer_type]
		rescue Exception => e
			puts e.inspect, args.inspect
			NewRelic::Agent.notice_error(e, {:args => args})
		ensure
			note.trigger_observer(args[:model_changes]) if !(args[:freshdesk_webhook] || args[:skip_automation]) || system_trigger?
		end
	end
end