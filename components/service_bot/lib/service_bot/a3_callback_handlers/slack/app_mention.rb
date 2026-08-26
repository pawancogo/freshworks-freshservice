# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class AppMention
        def initialize(params:)
          @params = params
        end

        def call
          MessageReceived.new(params: @params).call
        end
      end
    end
  end
end
