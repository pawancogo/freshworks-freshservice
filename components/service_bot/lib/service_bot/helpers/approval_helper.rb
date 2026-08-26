# frozen_string_literal: true
module ServiceBot::Helpers
  module ApprovalHelper
    include ServiceBot::Intents::Response::DefaultCard
    def add_action_button?(approval)
      user = User.current
      approvable = approval.approvable
      if approvable.is_a?(Itil::Change)
        private_note = agent_change_access?(user, approvable)
        reply_note = private_note || requester_change_access?(user.id, approvable)
      elsif approvable.is_a?(Helpdesk::Ticket)
        reply_note = agent_ticket_access?(user, approvable, :reply_note) || requester_ticket_access?(user.id, approvable, :reply_note)
        private_note = agent_ticket_access?(user, approvable, :private_note) || requester_ticket_access?(user.id, approvable, :private_note)
      end
      {reply_note: reply_note, private_note: private_note}
    end
    alias :check_user_access? :add_action_button?

    def private_note?(note_type)
      (:private_note).eql?(note_type)
    end

    def set_ticket_note_source_type(ticket, user, note_type)
      if user.agent?
        source = private_note?(note_type) ? Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] : Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['email']
        # if the agent is the requester of the ticket and does not have access to the ticket
        source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'] if !agent_ticket_access?(user, ticket, note_type) && requester_ticket_access?(user.id, ticket, note_type)
      else
        source = Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note']
      end
      source
    end

    def approval_note_failure(note_type)
      default_card(message: I18n.t("answer_bot.approval_#{note_type}_error"))
    end

    def build_approval_response_after_note_save(approval, note, note_type, module_type)
      @response_hash[:values] = ::Ticket::NoteBlueprint.render_as_hash(note, view: :channel_approval_note, root: :note, meta: {jwt_token: generate_jwt_token(approval)}) if ('ticket').eql?(module_type)
      @response_hash[:values] = Itil::NoteBlueprint.render_as_hash(note, view: :channel_approval_note, root: :note, meta: {jwt_token: generate_jwt_token(approval)}) if ('change').eql?(module_type)
      @response_hash[:template] = :approval_note
      @message = private_note?(note_type) ? I18n.t('answer_bot.private_note_success', model_type: module_type) : I18n.t('answer_bot.reply_note_success', model_type: module_type)
    end

    def approval_unavailable(replace_card: false)
      default_card(show_button: false, message: I18n.t('answer_bot.approval_unavailable'))
      @response_hash[:reply_to_id] = @payload[:replyToId] if replace_card
    end

    def archived_approval_response
      default_card(show_button: false, message: I18n.t('answer_bot.cant_perform_action_on_archived_ticket'))
    end

    private

    def agent_change_access?(user, change)
      return false unless user.agent?
      user.has_change_permission?(change) ? user.privilege?(:create_changes) || user.privilege?(:edit_changes) : false
    end

    def requester_change_access?(requester_id, change)
      (change.requester_id).eql?(requester_id)
    end

    def agent_ticket_access?(user, ticket, note_type)
      return false unless user.agent?
      private_note?(note_type) ? user.has_ticket_permission?(ticket) : user.has_ticket_permission?(ticket) && user.privilege?(:reply_ticket)
    end

    def requester_ticket_access?(requester_id, ticket, note_type)
      private_note?(note_type) ? false : (ticket.requester_id).eql?(requester_id)
    end

    def generate_jwt_token(approval)
      delegatee = !approval.delegatee_id.nil? && approval.delegatee_id.eql?(User.current&.id)
      approval.generate_jwt_token(delegatee)
    end
  end
end
