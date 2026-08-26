module ServiceBot
  module Responses
    class TextResponse < Response
      def initialize(args)
        @response_type = TEXT
        super(args)
      end

      def blueprint_view
        :text_response
      end

      def enrich_message(message)
        message.reply_type = @response_type
        message.reply = @message
        message.blueprint_view = :text_response
      end
    end
  end
end
