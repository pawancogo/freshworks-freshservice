# frozen_string_literal: true
module Ticket
    class TicketSummaryWorker < BaseWorker
      sidekiq_options queue: :ticket_summary, retry: 0
  
      def perform(args)
        args = args.deep_symbolize_keys if args.is_a?(Hash)
        args = args.first.deep_symbolize_keys if args.is_a?(Array) && args.first.is_a?(Hash)
        return unless Account.current
  
        set_current_user(args)
        Account.current.system_user_from_cache.make_current if args[:current_user_id].nil?
        ticket = Account.current.tickets.find_by(id: args[:ticket_id])
        return unless ticket
  
        options = args[:feature_name].nil? ? auto_resolution_options(ticket) : options_from_args(args)
        response = Ticket::TicketSummary.new(ticket: ticket, options: options).summary_suggestions_for_ticket
        Rails.logger.info("[TicketSummaryWorker] response for ticket_id=#{ticket.id} jid=#{jid}: #{response.inspect}")
        response
      end
  
      private
  
      def auto_resolution_options(ticket)
        target_lang = ticket.responder&.language || Account.current&.language || I18n.default_locale
        {
          request_id: jid,
          feature_name: :ticket_summary,
          summary_type: :brief,
          target_lang: target_lang.to_s,
          regenerate: false,
          native_mobile: false,
          auto_resolution: true,
          internal: false
        }
      end
  
      def options_from_args(args)
        {
          request_id: jid,
          feature_name: (args[:feature_name] || :ticket_summary).to_sym,
          summary_type: (args[:summary_type] || :brief).to_sym,
          target_lang: args[:target_lang].to_s,
          regenerate: !!args[:regenerate],
          native_mobile: !!args[:native_mobile],
          auto_resolution: !!args[:auto_resolution],
          internal: !!args[:internal]
        }
      end
    end
  end