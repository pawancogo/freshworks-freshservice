# frozen_string_literal: true
module Ticket
  class ResolvedSimilarTicketsSummary
    def initialize(ticket:, options: {})
      @ticket = ticket
      @options = options.with_indifferent_access
      @resolved_ticket_ids = @options[:resolved_ticket_ids]
    end

    def call
      Rails.logger.info("Similar Tickets Summary ML Request :: #{request_body}")
      response = MlServiceProxy.new(
        url: request_url,
        request_method: :post,
        body: request_body,
        additional_headers: additional_headers
      ).call
      Rails.logger.info("Similar Tickets Summary Response :: #{response.body}")
      response
    rescue => e
      Rails.logger.error("Similar Tickets Summary Error :: #{e.message}")
    end

    private

    def request_url
      "#{MlServiceConfig[:ml_base_path]}#{MlServiceConfig[:freddy_advice][:resolved_tickets_summary_path]}"
    end

    def additional_headers
      { 'account-id' => Account.current.id, 'product' => 'Freshservice' }
    end

    def request_body
      @request_body ||= begin
        {
          "resolved_similar_tickets": Ticket::TicketBlueprint.render_as_hash(resolved_similar_tickets, { view: :resolved_similar_ticket }),
          "context": context
        }
      end
    end

    def context
      {
        "user_id": User.current.id,
        "account_domain": Account.current.full_domain,
        "ticket_id": @ticket.display_id,
        "ti": @options[:request_id],
        "context_type": "resolved_similar_tickets_summary",
        "channel_name": channel_name,
        "lang": Ticket::FreddyTicketConstants.target_language(I18n.locale.to_s),
        "resolved_ticket_ids": @resolved_ticket_ids,
        "native_mobile": @options[:native_mobile]
      }
    end

    def channel_name
      @options[:channel_name] || Ticket::FreddyTicketConstants::RTS_CHANNEL[:resolved_similar_tickets_summary] % { account_id: Account.current.id, ticket_display_id: @ticket.display_id, user_id: User.current.id }
    end

    def resolved_similar_tickets
      @resolved_similar_tickets ||= Account.current.tickets.where(display_id: @resolved_ticket_ids)
    end
  end
end
