class Public::TicketsController < ApplicationController

  include SupportTicketControllerMethods
  include PublicUrlControllerHelper
  
  skip_before_action :check_privilege

  before_action :set_native_mobile, :load_ticket
  before_action :check_visibility
  before_action :check_agent_redirection, unless: :is_native_mobile?
  before_action :set_selected_tab

  helper_method :for_public

  def show
    @page_size = ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]
    respond_to do |format|
      format.html
      format.nmobile {
        hash = {}
        if check_agent_scope?
          hash.merge!(@ticket.as_json({:only => [:display_id], :root => 'helpdesk_ticket', :tailored_json => true}))
          hash.merge!(current_user.as_json({:only=>[], :methods=>[:can_edit_ticket_properties, :can_manage_tickets]}, true))
        else
          hash.merge!(@ticket.to_mob_public_json)
          public_notes = []
          if params[:paginate].eql?('true')
            preload_options = [:attachments, :attachments_sharable, :note_body, :user]
            # option to change the note order
            @notes = @ticket.public_notes.includes(preload_options).exclude_source('meta').exclude_source('feedback').limit(@page_size)
            @notes = @notes.newest_first if params[:order].eql?('desc')
          else
            @notes = @ticket.public_notes.exclude_source('meta').exclude_source('feedback')
          end

          @notes.each do |note|
            note_json = note.to_mob_public_json
            note_json['note']['body_html'] = note.full_text_html
            public_notes << note_json
          end
          hash.merge!({:public_notes => public_notes}) if !public_notes.empty?
        end
        render :json => hash
      }        
    end
	end

  private

  def load_ticket
    @show_public_page = true

    Sharding.run_on_replica do
      schema_less_ticket = current_account.schema_less_tickets.find_by(access_token: params[:id])
      @ticket = if schema_less_ticket
        schema_less_ticket.ticket&.from_non_archived_ws
      elsif Account.current.ticket_archival?
        archived_ticket = current_account.archived_tickets.exclude_archived_ws.find_by(access_token: params[:id])
        Helpdesk::Archived::Ticket.load_archived_associations(archived_ticket.display_id) if archived_ticket
      end
    end

    access_denied unless @ticket
  end

   def check_agent_redirection
    redirect_to helpdesk_ticket_url(@ticket, :format => params[:format]) if check_agent_scope?
   end

   def check_agent_scope?
    current_user && current_user.agent? && current_user.has_ticket_permission?(@ticket)
   end

  def set_selected_tab
    @selected_tab = :checkstatus
  end

  def for_public
    @show_public_page
  end

  # access denied if Account has restricted group enabled and try to access restricted group ticket.
  def check_visibility
    return unless current_account.secret_groups_enabled? && @ticket.group_id.present? && @ticket.group.restricted
    access_denied unless current_user.present? && (current_user.unaccessible_group_ids_to_user.exclude?(@ticket.group_id) || @ticket.requester_id.eql?(current_user.id) || @ticket.approvals.where(member_id: current_user.id).exists? || current_user.shared_ticket?(@ticket))
  end
end
