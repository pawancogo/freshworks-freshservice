# frozen_string_literal: true
class ServiceBot::ExperienceHandler::Slack::HomeTab::TicketFilter
  include Ticket::TicketField::TicketStatus
  include ServiceBot::ExperienceHandler::Slack::HomeTab::Paginate
  include ServiceBot::ExperienceHandler::Slack::HomeTab::AuthUrlHelper
  def initialize(params:)
    @params = params
  end

  def call
    view_home_page
  end

  private

  def view_home_page
    {
      'type': 'VIEW_PUBLISH',
      'user_id': profile_unique_id,
      'user_id_type': 'PROFILE_UNIQUE_ID',
      "view": SlackBlockKitBuilder.new(template: :user_app_home, params: template_params).render
    }
  end

  def template_params
    pagy, paginated_items = paginated_results
    {
      filter_type: 'tickets',
      tickets: ::Ticket::TicketBlueprint.render_as_hash(paginated_items, view: :service_bot_ticket_home_page, options: {page: page}),
      visibility: { show_ws_name: show_ws_name? },
      meta: {
        show_next_button: pagy.next.present?,
        show_previous_button: pagy.prev.present?,
        to: pagy.to, from: pagy.from,
        prev_page: pagy.prev,
        next_page: pagy.next
      }.merge(common_template_params)
    }
  end

  def paginated_results
    paginate_items(User.current.agent? ? new_open_tickets : all_unresolved)
  end

  def new_open_tickets
    return Account.current.tickets.none unless any_workspace_privilege?
    scoper.where(status: OPEN, responder_id: [User.current.id, nil]).order('created_at DESC')
  end

  def all_unresolved
    scoper.where(requester_id: User.current.id).unresolved.order('created_at DESC')
  end

  def scoper
    scope = Account.current.tickets.exclude_archived_ws.visible.includes(:responder, :requester, :ticket_status, :ticket_body)
    User.current.agent? ? scope.permissible(User.current) : scope
  end

  def any_workspace_privilege?
    User.current.user_workspaces(:manage_tickets).present?
  end

  def show_ws_name?
    User.current.agent?
  end
end
