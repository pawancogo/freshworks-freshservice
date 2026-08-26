# frozen_string_literal: true
module ServiceBot
  module Services
    class ChangeReplyNote
      include ServiceBot::Actions::ButtonAccessHelper

      delegate :errors, to: :note

      def initialize(params:, change:, channel_type:)
        @params = params
        @change = change
        @channel_type = channel_type
      end

      def execute
        note.save
      end

      def note
        @_note ||= @change.notes.build(@params)
      end

      def valid?
        user_has_privilege? && note_present?
      end

      private

      def user_has_privilege?
        return true if agent_change_access?(@change) || requester_change_access?(@change)
        note.errors.add(:base, no_access_error_message)
        false
      end

      def note_present?
        return true if @params[:body].present?
        note.errors.add(:base, I18n.t('answer_bot.ticket_reply_err'))
        false
      end

      def no_access_error_message
        @channel_type.eql?('MS_TEAMS') ? I18n.t('answer_bot.templates.ticket_no_access') : I18n.t('integrations.slack_template.ticket.no_access')
      end
    end
  end
end
