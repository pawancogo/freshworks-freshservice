# frozen_string_literal: true
module ServiceBot
  module Message
    module Msteams
      class Notifier
        MESSAGE_HANDLER = {
          sync_email: ServiceBot::Message::Msteams::SyncEmail
        }.with_indifferent_access
        MESSAGE_HANDLER.default = ServiceBot::Message::Msteams::Default

        def initialize(params:)
          @params = params
        end

        def call
          MESSAGE_HANDLER[@params[:handler]].new(params: @params.with_indifferent_access).call
        end
      end
    end
  end
end
