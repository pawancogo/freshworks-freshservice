# frozen_string_literal: true
module ServiceBot
  class Response
    attr_accessor :response_type

    TEXT = 'TEXT'
    CARD = 'INTERACTIVE'

    def initialize(args)
      @message = args[:user_message]
    end

    def blueprint_view
    end

    def enrich_message(message)
    end
  end
end
