#things to be set in the respective imports
# source mapping,requester_id,responder_id,subject,description,priority_mapping,group_id,
class Import::Services::Ticket
	include Import::Constants
	include Import::Servicenow::CommonFunctions
	attr_accessor :ticket_params
	attr_reader :custom_fields_params


	def initialize(params)
		@ticket_params = params[:ticket_params]
		@custom_fields_params = params[:custom_fields_params]
		#@import_logger = params[:import_logger]
		@current_account = params[:account] || Account.current
	end

	def create_ticket
		return false if check_ticket_exists @ticket_params[:import_id]
		@ticket_params[:created_at] = set_time @ticket_params[:created_at]
		@ticket_params[:updated_at] = set_time @ticket_params[:updated_at]
		#whether we need to check due_by validations and all [due_by should be greater than created_at time]
		@ticket_params[:frDueBy] = set_time @ticket_params[:frDueBy] 
		@ticket_params[:due_by] = set_time @ticket_params[:due_by] 		
		@ticket_params[:manual_dueby] = true if @ticket_params[:due_by] and @ticket_params[:frDueBy] 
		set_ticket_state
		@ticket_params[:due_by] = @ticket_params[:created_at]  if @ticket_params[:due_by] and @ticket_params[:due_by] < @ticket_params[:created_at]
		@ticket = @current_account.tickets.new(@ticket_params)
		if set_display_id_and_save_ticket
		    save_custom_field
		    return @ticket
		else
			return nil
		end
	end

	private

		def set_display_id_and_save_ticket		
			begin
				display_id_exist = @current_account.tickets.find_by(display_id: @ticket_params[:import_id])
				unless display_id_exist
					@ticket.display_id =  @ticket_params[:import_id]
				else
					@ticket.display_id = nil
				end  
				@ticket.save_ticket!
			rescue => e
				FsLogger.import("Ticket creation failed for account_id::#{@current_account.id}, display_id::#{@ticket.display_id} and reason is #{e.message},params is #{@ticket_params} ")
				return false
			end
		    true
		end

		def save_custom_field
			unless @custom_fields_params.blank?  
				begin    
					@ticket.ff_def = @current_account.ticket_field_def.id       
					@ticket.assign_ff_values(@custom_fields_params, @ticket)
					@ticket.flexifield.save
					# saving non filterable custom fields
					@ticket.non_filterable_data.save if @ticket.non_filterable_data.present?
				rescue ActiveRecord::StatementInvalid => e
					if e.message.include?("Mysql2::Error: Data too long")
						ff_char_aliases = @current_account.ticket_fields.custom_text_fields.map(&:name)
						@custom_fields_params.each do |ff_field_alias,ff_field_value|
							@custom_fields_params[ff_field_alias] = ff_field_value.truncate(255) if ff_char_aliases.include?(ff_field_alias.to_s) && ff_field_value.length > 255
						end
						@ticket.assign_ff_values(@custom_fields_params, @ticket)
						@ticket.flexifield.save
						@ticket.non_filterable_data.save if @ticket.non_filterable_data.present?
						FsLogger.import("Limit(255 chars) for custom text fields in ticket #{@ticket.display_id} was exceeded.So they are trimed to 255 chars")
					else
						FsLogger.import("Ticket Failed due to #{e.message} for ticket #{@ticket.display_id} when saving custom fields")
					end
				end
			end
		end

		def check_ticket_exists(import_id)
			@current_account.tickets.find_by(import_id: import_id)
		end

		def set_ticket_state
			ticket_state = {}
			if @ticket_params[:status] ==  5
				if @ticket_params[:tkt_state_attr][:resolved_at].present?
					ticket_state.merge!({:resolved_at => set_time(@ticket_params[:tkt_state_attr][:resolved_at])})
				else
					ticket_state.merge!({:resolved_at => set_time(@ticket_params[:tkt_state_attr][:closed_at])})
				end
			    ticket_state.merge!({:closed_at => set_time(@ticket_params[:tkt_state_attr][:closed_at])})
			    ticket_state[:closed_at] = ticket_state[:resolved_at] if ticket_state[:closed_at] < ticket_state[:resolved_at]
			    ticket_state[:status_updated_at] = ticket_state[:closed_at]

			elsif @ticket_params[:status] == 4
				ticket_state = {:resolved_at => set_time(@ticket_params[:tkt_state_attr][:resolved_at])}
				ticket_state[:status_updated_at] = ticket_state[:resolved_at]
			elsif @ticket_params[:status] == 3
				ticket_state = {:pending_since => set_time(@ticket_params[:tkt_state_attr][:pending_since])}
				ticket_state[:status_updated_at] = ticket_state[:pending_since]
			end
			if @ticket_params[:responder_id]
			    ticket_state[:assigned_at] =  set_time_or_nil(@ticket_params[:tkt_state_attr][:assigned_at])  
			    ticket_state[:first_assigned_at] = set_time_or_nil(@ticket_params[:tkt_state_attr][:first_assigned_at]) 
			end

			ticket_state[:created_at] = @ticket_params[:created_at]
			ticket_state[:updated_at] = @ticket_params[:updated_at]

			@ticket_params.delete(:tkt_state_attr)
			@ticket_params.merge!({:ticket_states_attributes => ticket_state})
		end
end