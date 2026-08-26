module ServiceBot
  module Responses
    class CardResponse < Response
      def initialize(args)
        @response_type = CARD
        @message = args[:user_message]
        @template = args[:data][:template]
        @values = args[:data][:values]
        @translations = args[:data][:translations]
        @query_info = args[:data][:query_info]
        @reply_to_id = args[:data][:reply_to_id]
        @version = args[:data][:version]
      end

      def blueprint_view
        :adaptive_card_response
      end

      def enrich_message(message)
        message.template = ServiceBot::Template.new(template: @template).call
        message.data = @values || {}
        message.reply_type = @response_type
        message.blueprint_view = blueprint_view
        message.query_info = @query_info
        message.title = @message
        message.translations = @translations
        message.reply_to_id = @reply_to_id
        message.version = @version
      end
    end
  end
end
