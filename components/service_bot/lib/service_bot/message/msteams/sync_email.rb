# frozen_string_literal: true
module ServiceBot
  module Message
    module Msteams
      class SyncEmail
        def initialize(params:)
          @params = params
        end

        def call
          notify_error
          email_sync
        end

        def notify_error
          ServiceBot::Message::Msteams::ErrorNotifier.new(params: @params).call
        end

        def email_sync
          IntegrationServices::Services::Freshchannel::EmailSync.new(params: @params).call
        end
      end
    end
  end
end
