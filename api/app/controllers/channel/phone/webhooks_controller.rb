class Channel::Phone::WebhooksController < ApiApplicationController

	include Phone::AuthConcern
	include WebhookConcern
	include Phone::ApiHelper
	include DefaultLocaleConcern
	include BusinessRules::ExecControllerMethods

	before_action :validate_freshcaller_app
	before_action :validate_params, except: :delete_account
	before_action :fetch_params, except: :delete_account
	before_action :load_call_attributes, except: :delete_account
	before_action :load_object, except: :delete_account

	def call_events
		send("process_#{params[:payload_type]}")
		return if params[:payload_type].to_sym.eql?(:call_notes)
		if @item.save
			render_response and return if params[:payload_type].to_sym.eql?(:add_ticket)
			render_data({status: "success"})
		else
			render_custom_errors(@item)
		end
	end

	def delete_account
		freshcaller_app and freshcaller_app.destroy
      	render '/request_response', status: 204
	end

	private

	def render_response
		response_data = { ticket: { id: @ticket.display_id, subject: @ticket.subject, created_at: @ticket.created_at } }
		render_data(response_data)
	end

	def process_call_updated
		create_ticket if (incoming_missed_call? and @options[:recording_duration].nil?)
		@item.config_data[:recording_status] = 'completed'
		set_call_details
	end

	def process_recording_updated
		create_ticket if incoming_voicemail?
		@item.config_data[:recording_status] = @options[:recording_url].present? ? 'completed' : 'inprogress'
		@item.config_data[:duration_in_seconds] = @options[:recording_duration]
		if @options[:transcription_status].present?
		  status = Phone::Constants::VOICEMAIL_TRANSCRIPTION_STATUS.value?(@options[:transcription_status]) ?
		    @options[:transcription_status] : Phone::Constants::VOICEMAIL_TRANSCRIPTION_STATUS[:in_progress]
		  @item.config_data[:transcription_status] = status
		end
		@item.config_data[:transcription] = @options[:transcription] if @options[:transcription].present?
		set_call_details
	end

	def process_add_ticket
		create_note
		freshcaller_add_resource(@item.remote_integratable_id, @ticket.display_id)
		@item.local_integratable = @note
	end

	def process_call_notes
		ticket_call? ? create_note : update_note
		head :not_found and return unless @item.local_integratable
		@ticket ||= @item.local_integratable.notable
		render_response
	end

	def load_object
 		call_id = @options[:id] || @options[:call_id]
 		@item = scoper.includes(:local_integratable).find_by(remote_integratable_id: call_id) unless params[:payload_type].to_sym.eql?(:call_updated)
		@item ||= scoper.build(remote_integratable_id: call_id)
 	end

 	def set_call_details
		@item.config_data[:from] = customer_title
		@item.config_data[:to] = agent_details
		@item.config_data[:type] = @options[:status]
	end

	def scoper
		freshcaller_app.integrated_resources
	end

	def fetch_params
		@options = params[cname][:payload] ? params[cname][:payload].dup : params[cname].dup
	end

	def validate_freshcaller_app
		render_request_error(:fc_not_linked, :forbidden) unless freshcaller_app
	end

	def validate_params
		#expecting nested params, and hence avoided params.permit
		validation = Phone::WebhookValidation.new(params[cname])
		render_errors(validation.errors, validation.error_options) and return unless validation.valid?
	end

	def load_call_attributes
  		webhook_delegator = WebhookDelegator.new(delegator_params)
		render_custom_errors(webhook_delegator, true) unless webhook_delegator.valid?
		@agent = webhook_delegator.agent
		@ticket = webhook_delegator.ticket
		@contact = webhook_delegator.contact || fetch_contact_with_number 
  	end

	def delegator_params
		d_params = {}
		d_params[:agent_email] = @options[:agent_email] || (@options[:agent_legs] && @options[:agent_legs].detect{|agent| (agent[:status] == 1) && ([1,4,7].include?agent[:connected_type])}.try(:[],:email))
		d_params[:ticket_display_id] = @options[:ticket_display_id]
		d_params[:contact_id] = @options[:contact_id]
		d_params
	end

	def create_note
		@ticket ||= @item.local_integratable
	   	@note = @ticket.notes.build(note_params)
      	@note.save_note
    end

    def update_note
    	@item.local_integratable.update(note_params) if @item.local_integratable
    end

	def create_ticket
		@ticket = current_account.tickets.build(ticket_params)
		@ticket.save!
		@item.local_integratable = @ticket
		freshcaller_add_resource(@item.remote_integratable_id, @ticket.display_id)
	end

end