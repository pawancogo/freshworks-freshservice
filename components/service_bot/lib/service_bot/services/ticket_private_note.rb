# frozen_string_literal: true

module ServiceBot
  module Services
    class TicketPrivateNote
      include ServiceBot::Actions::ButtonAccessHelper
      delegate :errors, to: :note

      def initialize(ticket:, params:, channel_type:)
        @params = params
        @params = @params.to_h.with_indifferent_access if @params.respond_to?(:to_h)
        @ticket = ticket
        @channel_type = channel_type
      end

      def execute
        note.save_note
      end

      def note
        @_note ||= @ticket.notes.build(attributes)
      end

      def valid?
        !archived_ticket_conversation? && user_has_privilege? && note_present?
      end

      private

      def user_has_privilege?
        return true if private_note_access?
        note.errors.add(:base, no_access_error_message)
        false
      end

      def note_present?
        return true if @params.dig(:note_body_attributes, :body_html).present?
        note.errors.add(:base, I18n.t('answer_bot.ticket_private_note_err'))
        false
      end

      def archived_ticket_conversation?
        return false unless Account.current.ticket_archival? && @ticket.archive_ticket?
        note.errors.add(:base, I18n.t('answer_bot.cant_perform_action_on_archived_ticket'))
        true
      end

      def attributes
        {
          incoming: false,
          private: true,
          source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'],
          user_id: User.current.id
        }.deep_merge(@params)
      end

      def no_access_error_message
        @channel_type.eql?('MS_TEAMS') ? I18n.t('answer_bot.templates.ticket_no_access') : I18n.t('integrations.slack_template.ticket.no_access')
      end
    end
  end
end
