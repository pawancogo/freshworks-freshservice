# frozen_string_literal: true

module ServiceBot::Intents
  class InteractiveActionIntent < Intent
    include ServiceBot::Helpers::ApprovalHelper
    include ServiceBot::Helpers::TicketHelper
    include ServiceBot::Helpers::NoteHelper
    include ArchivalConcern

    INTERACTIVE_ACTIONS = [:ticket_reply, :approval_approve, :approval_reject, :add_private_note]

    APPROVAL_I18N_KEYS = [:priority, :status, :approval_requested_by, :impact, :planned_start_date, :planned_end_date,
                          :change_requester, :request_for, :total_cost, :requested_item, :qty, :price, :approve, :reject, :more_details,
                          :submit, :approve_comment, :reject_comment, :view_all_approvals, :approval_action_success, :approval_completed, :add_a_comment, :reply, :private_note_comment, :add_private_note]

    def initialize(args)
      super(args)
      @action = args[:action]
      @payload = args
    end

    def construct_response_data
      case @action.to_sym
      when :fetch_approval, :agent_show_requested_tickets, :agent_show_assigned_tickets, :filter_tickets
        Sharding.run_on_replica do
          send(@action)
        end
      when :ticket_reply, :add_private_note, :why_i_cant_help_you_feedback
        send(@action)
      when :approval_approve
        approval_action(action: :approved)
      when :approval_reject
        approval_action(action: :rejected)
      when :approval_reply_note
        add_note_to_approval_item(note_type: :reply_note)
      when :approval_private_note
        add_note_to_approval_item(note_type: :private_note)
      when :thumbs_up_feedback
        send_helpful_note
        send_feedback_to_freddy
      when :thumbs_down_feedback
        send_not_helpful_note
        send_feedback_to_freddy
      end
    end

    private

    def why_i_cant_help_you_feedback
      ServiceBot::Freddy::Feedback.new(
        params: @payload.merge(event_source: ServiceBot::EVENT_SOURCE[:ms_teams]),
        trace_id: @payload[:trace_id],
        property: :why_not_helpful
      ).call
      @response_hash[:values] = { 'thanks': I18n.t('answer_bot.templates.thanks') }
      @response_hash[:template] = :thanks_for_feedback
      @response_hash[:reply_to_id] = @payload[:replyToId]
    end

    def agent_show_requested_tickets
      status, scope = parse_ticket_context
      ticket_list_data(scope: scope, status: status)
    end

    def agent_show_assigned_tickets
      @message = I18n.t('answer_bot.do_not_have_privilege') and return unless User.current.agent? && User.current.privilege?(:manage_tickets)
      status, scope = parse_ticket_context
      assigned_ticket_list(scope: scope, status: status)
    end

    def parse_ticket_context
      status = @payload[:status].to_sym
      scope = status.eql?(:resolved) ? :resolved_and_closed_tickets : :unresolved
      [status, scope]
    end

    def ticket_reply
      ticket = get_ticket_by_id(@payload[:ticket_id])
      return unless valid_ticket_reply?(ticket)
      update_ticket_card(ticket)
      note_build_attributes = {
        user_id: User.current.id,
        note_body_attributes: {body: @payload[:"reply_text_#{@payload[:ticket_id]}"]},
        private: false
      }
      note_build_attributes[:source] = User.current.agent? ? Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email'] : Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note']
      note_build_attributes[:incoming] = true if User.current.customer?
      build_note(ticket, note_build_attributes, :reply)
    end

    def add_private_note
      send_message_response(:ticket_private_note_deny) and return unless User.current.agent? && User.current.privilege?(:manage_tickets)
      ticket = Account.current.tickets.permissible(User.current).find_by(display_id: @payload[:ticket_id]) || fetch_archived_entity(@payload[:ticket_id])
      return unless valid_private_note?(ticket)
      update_ticket_card(ticket)
      note_build_attributes = {
        user_id: User.current.id,
        note_body_attributes: {body: @payload[:"private_note_text_#{@payload[:ticket_id]}"]},
        source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
      }
      build_note(ticket, note_build_attributes, :private_note)
    end

    def fetch_approval
      approval_unavailable(replace_card: false) and return unless approval
      archived_approval_response and return if approval.approvable_type.eql?(TicketConstants::ARCHIVED_TICKET_MODEL)
      @message = I18n.t('answer_bot.approval_cancelled') and return if approval.approvable_type.eql?('Helpdesk::Ticket') && approval.approvable.incident?
      note_action = add_action_button?(approval)
      @response_hash[:values] = Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail, root: :approval, meta: {reply_note: note_action[:reply_note], private_note: note_action[:private_note]})
      @response_hash[:template] = :approval_detail
      @response_hash[:translations] = translations(APPROVAL_I18N_KEYS)
      @message = nil
    end

    def approval_action(action:)
      approval_unavailable(replace_card: true) and return unless approval
      archived_approval_response and return if approval.approvable_type.eql?(TicketConstants::ARCHIVED_TICKET_MODEL)
      build_approval_response(approval)
      @message = nil
      remark = @payload[:"#{action}_remark"]
      save_approval_action(approval, remark, action) ? success_response(approval, remark) : failure_response(approval)
    end

    def save_approval_action(approval, remark, action)
      Account.current.approvals_writes_to_service? ? save_approval_in_service(remark, action, approval) : save_approval_in_db(remark, action, approval)
    end

    def save_approval_in_db(remark, action, approval)
      ServiceBot::Services::SaveApprovalAction.new(params: {remark: remark, action: action}, approval: approval).execute
    end

    def success_response(approval, remark)
      @response_hash[:translations] = translations(APPROVAL_I18N_KEYS, {human_display_id: approval.approvable.human_display_id, status: Itil::Approval.translate_status_by_key(approval.approval_status).downcase})
      @response_hash[:values] = Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail, root: :approval, meta: {action_success: true, action_remark: remark&.truncate(200)})
    end

    def failure_response(approval)
      case approval_error_message(approval)
      when 'invalid_remark'
        construct_invalid_remark_response(approval)
      when 'approval_already_completed'
        construct_completed_approval_response(approval)
      else
        @message = I18n.t('answer_bot.internal_server_error')
      end
    end

    def construct_completed_approval_response(approval)
      @response_hash[:translations] = translations(APPROVAL_I18N_KEYS, {human_display_id: approval.approvable.human_display_id, status: Itil::Approval.translate_status_by_key(approval_status(approval)).downcase})
      @response_hash[:values] = Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail, root: :approval, meta: {approval_completed: true})
    end

    def construct_invalid_remark_response(approval)
      note_action = add_action_button?(approval)
      @response_hash[:values] = Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail, root: :approval, meta: {error: I18n.t('answer_bot.reject_comment_mandatory'), reply_note: note_action[:reply_note], private_note: note_action[:private_note]})
    end

    def build_approval_response(approval)
      @response_hash[:template] = :approval_detail
      @response_hash[:reply_to_id] = @payload[:replyToId]
      @response_hash[:translations] = translations(APPROVAL_I18N_KEYS, {human_display_id: approval.approvable.human_display_id, status: Itil::Approval.translate_status_by_key(approval.approval_status)&.downcase})
    end

    def add_note_to_approval_item(note_type:)
      approval_unavailable(replace_card: true) and return unless approval
      archived_approval_response and return if approval.approvable_type.eql?(TicketConstants::ARCHIVED_TICKET_MODEL)
      @message = nil
      return unless approval_access?(approval, note_type)
      note = @payload[note_type]
      return if note_empty?(approval, note, note_type)
      update_approval_card(approval)
      set_approval_item_note(approval, note, note_type) # note can be public, private, reply
    end

    def approval_access?(approval, note_type)
      note_action = check_user_access?(approval)
      return true if note_action[note_type]
      build_approval_response(approval)
      @response_hash[:values] = Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail, root: :approval, meta: {error: I18n.t('answer_bot.approval_unauthorised_access'), reply_note: note_action[:reply_note], private_note: note_action[:private_note]})
      false
    end

    def note_empty?(approval, note, note_type)
      return false unless note.blank?
      build_approval_response(approval)
      error_type = private_note?(note_type) ? 'ticket_private_note_err' : 'ticket_reply_err'
      note_action = add_action_button?(approval)
      @response_hash[:values] = Itil::ApprovalBlueprint.render_as_hash(approval, view: :channel_detail, root: :approval, meta: {error: I18n.t("answer_bot.#{error_type}"), reply_note: note_action[:reply_note], private_note: note_action[:private_note]})
      true
    end

    def set_approval_item_note(approval, note, note_type)
      approvable = approval.approvable
      success = set_ticket_note(approval, approvable, note, note_type) if 'Helpdesk::Ticket'.eql?(approval.approvable_type)
      success = set_change_note(approval, approvable, note, note_type) if 'Itil::Change'.eql?(approval.approvable_type)
      approval_note_failure(note_type) unless success
    end

    def set_ticket_note(approval, ticket, note, note_type)
      user = User.current
      source = set_ticket_note_source_type(ticket, user, note_type)
      ticket_note = ticket.notes.build(
          {
              user_id: user.id,
              note_body_attributes: {body: note},
              source: source,
              private: private_note?(note_type),
              incoming: user.customer?
         })
      return false unless ticket_note.save_note
      build_approval_response_after_note_save(approval, ticket_note, note_type, 'ticket')
      true
    end

    def set_change_note(approval, change, note, note_type)
      change_note = change.notes.build(
          {
              user_id: User.current.id,
              private: private_note?(note_type),
              body: note
          })
      return false unless change_note.save
      build_approval_response_after_note_save(approval, change_note, note_type, 'change')
      true
    end

    def filter_tickets
      @message = I18n.t('answer_bot.lost_privilege') and return unless User.current.agent? && User.current.privilege?(:manage_tickets)
      query_conditions = build_query_condition
      tickets = Account.current.tickets.select([:id, :display_id, :subject, :ticket_type]).assigned_to(User.current).visible
                    .where(query_conditions).order(id: :desc).limit(AGENT_TICKET_LIST_SIZE)
      @message = I18n.t('answer_bot.no_ticket_to_list') and return if tickets.blank?
      construct_filter_tkt_response(tickets, query_conditions)
    end

    def build_query_condition
      query_conditions = {}
      [:status, :priority].each do |q|
        query_conditions[q.to_sym] = @payload[q].split(',').map(&:to_i) if @payload[q].present?
      end
      query_conditions
    end

    def construct_filter_tkt_response(tickets, query_conditions)
      @response_hash[:values] = ::Ticket::TicketBlueprint.render_as_hash(tickets, view: :channel_agent_list, root: :tickets, meta: {tickets_count: tickets.length})
      @response_hash[:translations] = translations(AGENT_TICKETS_I18_KEYS)
      @response_hash[:template] = :agent_ticket_list
      @message = construct_filter_message(query_conditions)
    end

    def construct_filter_message(query_conditions)
      return I18n.t('answer_bot.no_filter_applied') if query_conditions.empty?
      filter_texts = applied_filters_message(query_conditions)
      "#{I18n.t('answer_bot.applied_filters')} #{filter_texts.join(" | ")}"
    end

    def applied_filters_message(query_conditions)
      filter_texts = []
      filter_texts << "#{I18n.t('answer_bot.templates.priority')}: **#{query_conditions[:priority].map { |v| TicketConstants.translate_priority_name(v) }.join(", ")}**" if query_conditions[:priority].present?
      filter_texts << "#{I18n.t('answer_bot.templates.status')}: **#{Helpdesk::TicketStatus.status_names_by_key(Account.current).values_at(*query_conditions[:status]).join(", ")}**" if query_conditions[:status].present?
      filter_texts
    end

    def update_ticket_card(ticket)
      ServiceBot::UpdateTicketCard.new(ticket: ticket, reply_to_id: @payload[:replyToId]).call
    end

    def update_approval_card(approval)
      ServiceBot::UpdateApprovalCard.new(approval: approval, reply_to_id: @payload[:replyToId]).call
    end

    def approval_status(approval)
      @_approval_status ||= approval_peer_responded?(approval) ? approval_level_status : approval.approval_status
    end

    def approval_peer_responded?(approval)
      approval.approval_status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
    end

    def approval_group_peer_responded?
      approval.group.status.eql?(Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:peer_responded])
    end

    def approval_level_status
      Account.current.approvals_writes_to_service? ? approval_group_status : approval.get_nth_level_approval_status(approval.approvable, approval.level_id)
    end

    def approval_group_status
      approval_group_peer_responded? ? approval.chain.status : approval.group.status
    end

    def send_helpful_note
      @response_hash[:values] = { message:  I18n.t('answer_bot.templates.thanks_for_feedback_msg') }
      @response_hash[:template] = :simple_message_text
      @response_hash[:reply_to_id] = @payload[:replyToId]
    end

    def send_not_helpful_note
      @response_hash[:values] = { show_button: true, message:  I18n.t('answer_bot.templates.not_helpful_feedback'), raise_a_ticket: I18n.t('answer_bot.templates.raise_a_ticket') , feedback_meta: feedback_meta_data }
      @response_hash[:template] = :simple_message_text
      @response_hash[:reply_to_id] = @payload[:replyToId]
    end

    def send_feedback_to_freddy
      ServiceBot::Freddy::Feedback.new(trace_id: @payload[:trace_id], params: feedback_params, property: :solution_suggestions_feedback).call
    end

    def feedback_meta_data
      { trace_id: @payload[:trace_id], conversation_id: @payload[:conversation_id], query_text: @payload[:query_text], account_id: @payload[:account_id], is_helpful: false }
    end

    def feedback_params
      { event_source: ServiceBot::EVENT_SOURCE[:ms_teams], is_helpful: @payload[:is_helpful], conversation_id: @payload[:conversation_id] }
    end

    def approval
      @approval ||= Account.current.approvals_writes_to_service? ? approval_from_service : approval_from_db
    end

    def approval_from_service
      ServiceBot::Approval::ServiceHandler.new(approval_id: @payload[:approval_id]).approval
    end

    def approval_from_db
      ServiceBot::Approval::ServiceHandler.new(approval_id: @payload[:approval_id]).itildesk_approval
    end

    def save_approval_in_service(remark, action, approval)
      @approval_resp = ::Approval::ApprovalActionService.call(
        params: {
          id: approval.id,
          approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[action],
          remark: remark,
        },
        options: { client_type: :private, view: :private_index },
        action: :update_approval
      )
      @approval = ServiceBot::Approval::ServiceHandler.new(approval_id: approval.id).approval if @approval_resp.response[:approvals].present?
      @approval_resp.success?
    end

    def approval_error_message(approval)
      Account.current.approvals_writes_to_service? ? @approval_resp.response.dig(:errors, 0, :message) : approval.errors.messages[:base][0]
    end
  end
end
