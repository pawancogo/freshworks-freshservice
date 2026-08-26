# frozen_string_literal: true
module Ticket
  class ResponseSuggester
    include Ticket::FreddyTicketsHelper
    attr_reader :ticket, :options
    def initialize(ticket:, options: {})
      @ticket = ticket
      @options = options
      @total_bytesize = 0
    end

    def suggested_articles_and_groups_for_ticket
      MlServiceProxy.new(url: request_url(:article_suggestions_path), request_method: :post, body: article_suggestions_request_body, additional_headers: additional_headers).call
    end

    def response_suggestions_for_ticket(suggested_articles_and_groups)
      MlServiceProxy.new(url: request_url(intent_based_path), request_method: :post, body: response_suggestions_request_body(suggested_articles_and_groups), additional_headers: additional_headers).call
    end

    private

    def article_suggestions_request_body
      {
        account_id: ticket.account_id,
        ticket_id: ticket.display_id,
        subject: ticket.subject,
        description: ticket.description
      }
    end

    def response_suggestions_request_body(suggested_articles_and_groups)
      req_body = {}
      req_body.tap do |body|
        body[:ticket_id] = ticket.display_id
        body[:subject] = ticket.subject
        body[:description] = ticket.description
        body[:target_lang] = Ticket::FreddyTicketConstants.target_language(suggested_articles_and_groups[:target_lang])
        body[:context] = { user_id: User.current.id, channel_name: channel_name, account_domain: Account.current.full_domain, ti: options[:request_id], ticket_id: ticket.display_id, context_type: Ticket::FreddyTicketConstants::CALLBACK_CONTEXT_TYPE[options[:intent_name]], lang: body[:target_lang] }
        body[:articles] = suggested_articles_and_groups[:articles].map { |article_id| {id: article_id} } if article_summary?
        body[:filtered_articles] = suggested_articles_and_groups[:filtered_articles] if article_summary?
        body[:groups] = suggested_articles_and_groups[:groups].map { |group_id| { id: group_id } } if article_summary?
        body[:conversations] = add_conversations_content if include_conversations?
      end
    end

    def fetch_notes
      ticket.notes.visible.exclude_source('meta').newest_first.includes(:note_body, :user).limit(20)
    end

    def extract_plain_text(content)
      Helpdesk::HtmlSanitizer.plain(content).squish
    end

    def channel_name
      Ticket::FreddyTicketConstants::RTS_CHANNEL[options[:intent_name]] % { ticket_display_id: ticket.display_id, user_id: User.current.id }
    end
    def include_conversations?
      !article_summary? && @total_bytesize <= Ticket::FreddyTicketConstants::RESPONSE_SUGGESTER_BYTESIZE
    end

    def request_url(api_type)
      "#{MlServiceConfig[:ml_base_path]}#{MlServiceConfig[:freddy_advice][api_type]}"
    end

    def additional_headers
      {'account-id' => Account.current.id}
    end

    def intent_based_path
      options[:intent_name].eql?(:response_suggester) ? :response_suggestion_path : "#{options[:intent_name]}_path".to_sym
    end

    def article_summary?
      options[:action].eql?(:generate_article_summary)
    end
  end
end
