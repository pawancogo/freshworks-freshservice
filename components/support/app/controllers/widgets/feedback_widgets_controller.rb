class Widgets::FeedbackWidgetsController < SupportController

  skip_before_action :check_privilege, :verify_authenticity_token, raise: false
  before_action :check_widget_permission, only: :new
  before_action :build_item, only: :new
  before_action :set_native_mobile, :check_ticket_permission, :whitelist_ticket_params, only: [:create]
  before_action :build_ticket, only: [:create]
  before_action :allow_iframe_requests
  before_action :sanitize_params, only: [:new]

  include SupportTicketControllerMethods
  include Helpdesk::Permission::Ticket

  def new
    respond_to do |format|
      format.html{
        @widget_form = true
        @ticket_fields = current_portal.customer_editable_ticket_fields(workspace: Workspace.primary_workspace).to_a
        @ticket_fields_def_pos = ["default_requester", "default_subject", "default_description"]
        render layout: WIDGET_LAYOUT
      }
      format.json{ render :json => {:fd_status => current_account.paid?}}
    end
  end
  
  def thanks
    render layout: WIDGET_LAYOUT
  end
  
  def create
    # As a security fix, we have added 'whitelist_ticket_params'. This will allow values for portal editable fields alone.
    # Since source is portal's non-editable field, we are setting it back to 'feedback_widget'
    set_ticket_source unless current_user&.agent?

    if create_the_ticket
      respond_to do |format|
        format.html { render action: :thanks, layout: WIDGET_LAYOUT}
        format.xml  { head 200}
        format.nmobile { render :json => {:success => true}}
      end
    else
      render action: :new, layout: WIDGET_LAYOUT
    end
    
  end

  private 

    def build_item
      @ticket = current_account.tickets.new
      @ticket.build_ticket_body
      @ticket.source = Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:feedback_widget]
    end

    def check_ticket_permission
      if (!current_user) || (current_user && !current_user.agent?)
        unless can_create_ticket?(params[:helpdesk_ticket][:email])
          redirect_back(fallback_location: root_url, flash: {error: true})
        end
      end
    end

    def check_widget_permission
      return if current_account.feedback_widget_enabled?
      render action: :forbidden, layout: WIDGET_LAYOUT
    end

    def set_ticket_source
      @ticket.source = Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:feedback_widget]
    end

    def sanitize_params
      params_hash(params).map do |key, value|
        if value.present?
          params[key] = RailsFullSanitizer.sanitize value if value.is_a? String
          params[:helpdesk_ticket][:description] = RailsFullSanitizer.sanitize params[:helpdesk_ticket][:description] if (value.is_a? Hash) && params[:helpdesk_ticket]&.[](:description)
        end
      end
    end
end
