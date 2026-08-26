# frozen_string_literal: true

module ServiceBot
  module Services
    class AutoTicketCreation
      include ServiceBot::Services::Concerns::AutoTicketAttachmentHandler

      attr_reader :ticket, :errors

      def initialize(params:, user_query:)
        @params = params
        @user_query = user_query
        @errors = {}
        @ticket = nil
        @account = Account.current
      end

      def execute
        create_ticket
      end

      def valid?
        @errors.empty?
      end

      private

      def create_ticket
        begin
          @ticket = Account.current.tickets.new(ticket_attributes)
          associate_attachments_to_model(@ticket)
          @ticket.save_ticket!
          true
        rescue => e
          @errors[:ticket_creation] = "Failed to create ticket: #{e.message}"
          Rails.logger.error("Auto ticket creation failed: #{e.message}, account: #{Account.current.id}")
          false
        end
      end

      def ticket_attributes
        {
          email: user.email,
          subject: ticket_subject,
          ticket_body_attributes: { description_html: ticket_description },
          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:slack],
          tag_names: [ticket_tag].compact
        }
      end

      def user
        @_user ||= @account.users.find_by(id: user_id) || @account.system_user_from_cache
      end

      def user_id
        @params.dig(:channel_context, :user_id)
      end

      def ticket_subject
        I18n.t('answer_bot.templates.auto_ticket_subject', user_name: user.name)
      end

      def ticket_description
        cleaned_query = @user_query.to_s.gsub(ServiceBot::SLACK_ARCHIVE_LINK_REGEX, '').strip
        "#{I18n.t('answer_bot.templates.auto_ticket_user_query', query: cleaned_query)}\n\n"
      end

      def ticket_tag
        handover_config = Config.agent_handover_links&.config || {}
        channel = @params.dig(:channel_context, :channel_type)&.to_sym
        handover_config.dig(channel, :ticket_tag)
      end
    end
  end
end
