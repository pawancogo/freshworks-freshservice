# frozen_string_literal: true
module ServiceBot
  module Message
    module Msteams
      class Default
        def initialize(params:)
          @params = params
        end

        def call
          ServiceBot::Message::Msteams::ErrorNotifier.new(params: @params).call
        end
      end
    end
  end
end
