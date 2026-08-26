module ServiceBot::Intents
  class StaticActionsIntent < Intent
    include ServiceBot::Helpers::TicketHelper
    include ServiceBot::Intents::Response::DefaultCard
    include ArchivalConcern

    STATIC_ACTIONS = [:show_my_tickets, :show_my_closed_tickets, :show_my_pending_tickets, :show_my_approvals, :educate_user,
                      :greeting_with_educate_user, :show_specific_ticket, :filter_my_tickets, :report_incident]

    DEFAULT_LIST_SIZE = 6

    AGENT_OPTION_I18N = [:agent_option_message, :agent_option_sub_message, :assigned_to_me, :requested_by_me,
                         :echo_assigned_to_me, :echo_requested_by_me]

    def initialize(args)
      super(args)
      @action = @intent_meta[:action]
    end

    def construct_response_data
      if STATIC_ACTIONS.include?(@action.to_sym)
        Sharding.run_on_replica do
          send(@action)
        end
      else
        # TODO Invalid Static intent . Need to error out.
      end
    end

    private

    def educate_user
      @message = I18n.t('answer_bot.educate_user',  user_name: User.current.first_name(strip: true) )
      @response_hash[:translations] = translations([:pending_approvals, :show_my_tickets])
      @response_hash[:template] = :educate_user
      # Only (allowed requesters) or agents can reach here. So if current user is requester then it's automatically allowed.
      @response_hash[:values] = {meta: {show_approvals: true}}
    end

    def   greeting_with_educate_user
      @message = I18n.t('answer_bot.greeting_with_educate_user')
    end

    def report_incident
      @message = @intent_meta&.dig(:arguments, :message) || I18n.t('answer_bot.report_incident_default')
      default_card(message: @message, is_helpful: true)
    end

    def show_agent_options(status: :open)
      @response_hash[:query_info] = status
      @response_hash[:response_type] = :card
      @response_hash[:translations] = translations(AGENT_OPTION_I18N, {query_info: status})
      @response_hash[:template] = :agent_ticket_option
    end

    def filter_my_tickets
      @message = I18n.t('answer_bot.select_filter')
      User.current.agent? ? build_agent_filter_response : build_req_filter_response
    end

    def build_req_filter_response
      @response_hash[:translations] = translations(REQ_FILTER_TICKET_I18N_KEYS)
      @response_hash[:template] = :filter_tickets_requester
      @response_hash[:response_type] = :card
    end

    def build_agent_filter_response
      @message = I18n.t('answer_bot.do_not_have_privilege') and return unless User.current.privilege?(:manage_tickets)
      @response_hash[:translations] = translations(AGENT_FILTER_TICKET_I18N_KEYS)
      @response_hash[:template] = :filter_tickets_agent
      @response_hash[:values] = {choices: {
          priorities: TicketConstants::PRIORITIES.map { |i| {title: TicketConstants.translate_priority_name(i[2]), value: i[2].to_s} },
          statuses: Helpdesk::TicketStatus.status_names_by_key(Account.current).map { |key, value| {title: value, value: key.to_s} }
      }}
    end

    def show_my_tickets
      show_tickets(scope: :unresolved, status: :open)
    end

    def show_my_closed_tickets
      show_tickets(scope: :resolved_and_closed_tickets, status: :resolved)
    end

    def show_my_pending_tickets
      show_tickets(scope: :unresolved, status: :pending)
    end

    def show_tickets(scope:, status:)
      User.current.agent? ? show_agent_options(status: status) : ticket_list_data(scope: scope, status: status)
    end

    def show_specific_ticket
      @message = nil
      @message = I18n.t('answer_bot.ticket_not_found') and return unless User.current.agent? && User.current.privilege?(:manage_tickets)
      ticket = fetch_specific_ticket
      @message = I18n.t('answer_bot.ticket_not_found') and return unless ticket.present?
      build_ticket_response(ticket)
    end

    def fetch_specific_ticket
      regexp = /(?<type>INC|SR|CASE|QUERY|ISSUE|REQ)-(?<id>\d+)/
      match_data = @query_text.upcase.match(regexp)
      return unless match_data.present?
      display_id = match_data[:id]
      (User.current.agent? ? Account.current.tickets.exclude_archived_ws.permissible(User.current) : User.current.tickets.exclude_archived_ws).find_by(display_id: display_id) || fetch_archived_entity(display_id, true)
    end

    def show_my_approvals
      approval_list_data(scope: :requested_approvals, status: :pending)
    end

    def approval_list_data(scope:, status:)
      approvals = Account.current.approvals_writes_to_service? ? approvals_list_from_service : approvals_list_from_db
      @message = I18n.t('answer_bot.all_caught_up') and return if approvals.blank?
      @response_hash[:query_info] = status
      @response_hash[:values] = Itil::ApprovalBlueprint.render_as_hash(approvals, view: :channel_list, root: :approvals, meta: {approvals_count: approvals.length})
      @response_hash[:template] = :approval_list
      @response_hash[:translations] = translations(approvals_i18n_keys)
      @message = I18n.t('answer_bot.approvals_show_message', user_name: User.current.first_name(strip: true))
    end

    def approvals_i18n_keys
      [:fetch_approval_display, :view_all_approvals]
    end

    def approvals_list_from_service
      ServiceBot::Approval::ServiceHandler.new(options: { per_page: DEFAULT_LIST_SIZE }).pending_approvals_with_meta[:approvals]
    end

    def approvals_list_from_db
      Account.current.approvals.newest.itil_approvals(User.current.id).includes([:approvable]).send(:requested_approvals).limit(DEFAULT_LIST_SIZE)
    end
  end
end
