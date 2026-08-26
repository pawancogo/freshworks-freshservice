# frozen_string_literal: true
# As Channel::TicketsController is already in use, for slack integration,
# have moved into Channel::ServiceBot::TicketsController namespace

class Ticket::Channel::ServiceBot::TicketsController < ::Ticket::TicketsController
  include ServiceBotConcern
  include ServiceBot::Channels::ConfirmationMessage

  before_action :update_access?, only: :update
  skip_before_action :after_load_object, only: :show
  before_action :tickets_access?, only: [:index, :show, :filter]
  after_action -> { confirm_message(@ticket.id) }, only: [:create], if: :ticket_created?

  def index
    @response_data = channel_response(payload: tickets_json)
    render '/response', status: :ok
  end

  def filter
    @parsed_params << " AND #{workspace_permission('ticket')}" if current_user.agent?
    result = fetch_filter_results
    @response_data = channel_response(payload: filter_payload(result))
    render '/response', status: :ok
  rescue Exception => e
    handle_filter_error(e)
  end

  def show
    @response_data = channel_response(payload: ticket_json)
    render '/response', status: :ok
  end

  private

  def filter_page
    params[:page] ? params[:page].to_i : ApiSearchConstants::DEFAULT_PAGE
  end

  def filter_per_page
    params[:per_page] ? params[:per_page].to_i : ApiSearchConstants::MAX_ITEMS_PER_PAGE
  end

  def fetch_filter_results
    ::Ticket::Channel::ServiceBot::TicketFilterService.call(
      account:       current_account,
      parsed_params: @parsed_params,
      page:          filter_page,
      per_page:      filter_per_page
    )
  end

  def filter_payload(result)
    {
      helpdesk_agent: current_user.agent?,
      tickets: ::Ticket::TicketBlueprint.render_as_hash(result[:tickets], view: :service_bot_ticket),
      total: result[:total]
    }.merge(ticket_privilege)
  end

  def handle_filter_error(error)
    Rails.logger.info("ServiceBot filter error account: #{current_account.id} and user_id #{current_user.id}")
    NewRelic::Agent.notice_error(error)
  end

  def validation_class
    ServiceBot::TicketValidation
  end

  def delegator
    ServiceBot::TicketDelegator
  end

  def ticket_created?
    (@ticket || @item).id
  end

  def tickets_json
    { helpdesk_agent: current_user.agent?, tickets: ::Ticket::TicketBlueprint.render_as_hash(tickets, view: :service_bot_ticket)}.merge(ticket_privilege)
  end

  def ticket_json
    { helpdesk_agent: current_user.agent?, ticket: ::Ticket::TicketBlueprint.render_as_hash(ticket, view: :service_bot_ticket_show)}
  end

  def scoper
    return [] unless current_user
    scope = current_account.tickets.visible.exclude_archived_ws.includes(:responder, :requester, :ticket_status, :ticket_body)
    current_user.agent? ? scope.permissible(current_user) : scope
  end

  def ticket
    scoper.find_by!(display_id: params[:id])
  end

  def ticket_privilege
    return {} if current_user.customer?
    { privilege: { edit_ticket: current_user.privilege?(:edit_ticket_properties), reply_ticket: current_user.privilege?(:reply_ticket)}}
  end

  def update_access?
    return if current_user.agent? && current_user.privilege?(:edit_ticket_properties)
    forbidden
  end

  def tickets_access?
    forbidden if current_user.agent? && !current_user.privilege?(:manage_tickets)
  end

  def new_open_tickets
    scoper.where(status: OPEN, responder_id: [current_user.id, nil]).order('created_at DESC')
  end

  def all_unresolved
    scoper.where(requester_id: current_user.id).unresolved.order('created_at DESC')
  end

  def tickets
    paginate_items(current_user.agent? ? new_open_tickets : all_unresolved)
  end

  def decorate_objects
    @items = scoper
  end

  def render_response(options)
    if update?
      response_hash = {
        domain: current_account.host,
        ticket: {
          id: @item.display_id,
          type: @item.ticket_type
        }
      }
      render_data(response_hash)
    elsif create?
      @response_data = channel_response(payload: ::Ticket::TicketBlueprint.render_as_hash(@item, view: :service_bot_ticket, root: :ticket))
      render '/response', status: :created
    else
      super
    end
  end
end
