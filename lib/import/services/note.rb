#set_note_body_attributes_html in respective imports
class Import::Services::Note
	
	include Import::Servicenow::CommonFunctions

	attr_accessor :note_hash,:ticket

	def initialize(params)
		@note_hash = params[:note_params]
		@ticket = params[:ticket]
		@current_account = Account.current 
	end

	def create_note
		begin
		    user = @current_account.all_users.find @note_hash[:user_id]
		    if user.customer?
		    	@note_hash[:incoming] = true
		    	@note_hash[:private] = false
		    end
			@note_hash[:source] = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note']
			@note_hash[:account_id] = @current_account.id
			@note = @ticket.notes.build(@note_hash)
			@note.save_note
			update_ticket_states
			return true
	    rescue => e 
             FsLogger.import("Note Creation Failed for account_id::#{@current_account.id}, ticket INC #{@ticket.display_id},reason: #{e.message},note_params => #{@note_hash}")
             return false 
	    end
	end
  
    private

	    def update_ticket_states	    	
	    	if @note.incoming
	    		@ticket.ticket_states.requester_responded_at = @note.created_at
	    	elsif !@note.private
	    		@note.update_note_level_resp_time(@ticket.ticket_states)
	    		@ticket.ticket_states.agent_responded_at = @note.created_at
	    		@ticket.ticket_states.set_first_response_time(@note.created_at)
	    	end
	    end
end