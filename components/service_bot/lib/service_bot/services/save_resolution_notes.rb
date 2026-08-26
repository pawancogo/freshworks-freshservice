# frozen_string_literal: true

module ServiceBot
  module Services
    class SaveResolutionNotes
      def initialize(ticket)
        @ticket = ticket
      end

      def call
        return unless save_resolution_note?
        resolution_note = fetch_resolution_note_from_redis
        return if resolution_note.blank?
        @ticket.update_ticket_attributes(resolution_notes_attributes: resolution_note)
      rescue => e
        Rails.logger.error("Failed to save resolution notes for ticket #{@ticket&.display_id}: #{e.message}")
      end

      private

      def save_resolution_note?
        Account.current.ticket_resolution_notes_enabled? && Account.current.freddy_copilot_addon?
      end

      def resolution_notes_key
        ::Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {
          account_id: Account.current.id,
          ticket_display_id: @ticket.display_id
        }
      end

      def cached_resolution_data
        BaseRedis.get_full_hash(resolution_notes_key)
      end

      def fetch_resolution_note_from_redis
        text = parse_generated_text
        return nil if text.blank?
        resolution_note_attributes(text)
      rescue JSON::ParserError => e
        Rails.logger.error("Failed to parse resolution notes from Redis: #{e.message}")
        nil
      end

      def parse_generated_text
        data_json = resolution_data_for_language
        return nil if data_json.blank?
        JSON.parse(data_json)['generated_text']
      end

      def resolution_data_for_language
        cached_data = cached_resolution_data
        return nil if cached_data.blank?
        cached_data[ticket_language_key]
      end

      def resolution_note_attributes(text)
        {
          notes: Helpdesk::HtmlSanitizer.plain(text).squish,
          notes_html: text,
          user_id: Account.current.system_user_from_cache.id
        }
      end

      def ticket_language_key
        lang = @ticket.ticket_lang || @ticket.responder&.language || Account.current.language || I18n.default_locale
        ::Ticket::FreddyTicketConstants.target_language(lang.to_s)
      end
    end
  end
end
