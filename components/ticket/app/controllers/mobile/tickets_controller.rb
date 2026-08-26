class Mobile::TicketsController < ApplicationController  
  include Helpdesk::TicketsHelper
  include ::Ticket::Mobile::Controllers
  include ActionView::Helpers::CsrfHelper
  include HelpdeskControllerMethods

  before_action :require_user_login

  skip_before_action :check_privilege, only: :ticket_properties

  before_action :set_native_mobile, only: [:ticket_properties, :load_reply_emails, :mobile_filter_count, :get_filtered_tickets]

  MOBILE_FILTERS = [ :overdue, :due_today, :on_hold, :open, :new ]
  
  MAX_TICKET_LIMIT = 60

  def ticket_properties
    render json: ticket_props
  end

  def load_reply_emails
    reply_emails = current_account.features_included?(:personalized_email_replies) ? current_account.reply_personalize_emails(current_user.name) : current_account.reply_emails
    render :json => reply_emails
  end

   def mobile_filter_count    
    agent_filter = params[:agent_filter] == "true"
    counts_hash  = {}
    MOBILE_FILTERS.each do |element|
      counts_hash[element] = {
        :count => filter_count(element, (element != :new && agent_filter))
      }
    end
    render :json => counts_hash
  end

  def get_filtered_tickets
    agent_filter = params[:agent_filter] == "true"
    params[:wf_per_page] = params[:limit].to_i > MAX_TICKET_LIMIT ? MAX_TICKET_LIMIT : params[:limit].to_i
    ticket_list = filter_tickets(agent_filter)
    tickets_json = ticket_list.map(&:to_mob_json_index)
    
    respond_to do |format|
      format.nmobile {
        render json: { tickets: tickets_json, top_view: top_view }        
      } 
    end
  end

  private

  def filter_count(selector, agent_filter=false)
      Sharding.run_on_replica do
        tickets = filter_tickets(agent_filter,selector)
        tickets.unresolved.count
      end
    #end
  end

  def filter_tickets(agent_filter,selector = nil)
    filter_scope   = current_account.tickets.exclude_archived_ws.permissible(current_user)
    filter_scope   = filter_scope.assigned_to(current_user) if agent_filter
    unless selector.nil?  
      filter_tickets = ::Ticket::TicketsFilter.filter_records(filter(selector), current_user, filter_scope)
    else
      if is_num?(params[:filter_name])
        @ticket_filter = current_account.ticket_filters.find_by(id: params[:filter_name])
        @ticket_filter.query_hash = @ticket_filter.data[:data_hash]
        @ticket_filter.attributes['data']['wf_per_page'] = params[:wf_per_page]
        params.merge!(@ticket_filter.attributes["data"])
      end
      filter_tickets = filter_scope.filter_records(params: params, filter: 'Helpdesk::Filters::CustomTicketFilter')
    end 
    filter_tickets
  end

  def is_num?(str)
    Integer(str.to_s)
   rescue ArgumentError
    false
   else
    true
  end

end
