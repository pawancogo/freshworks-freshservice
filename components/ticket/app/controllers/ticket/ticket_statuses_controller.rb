class Ticket::TicketStatusesController < Ticket::ApplicationController

	skip_before_action :validate_filter_params
	
	def index
    	@json_response  = Helpdesk::TicketStatus.status_names_by_key(current_account).to_json
    	render "/json_response"
  	end
end