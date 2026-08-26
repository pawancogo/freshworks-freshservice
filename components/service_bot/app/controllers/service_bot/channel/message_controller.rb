# frozen_string_literal: true
# channel conversation happens in 2 trancations
# transaction_1(sync) : FRESHCHANNEL -> FRESHSERVICE -> -> FREDDY(optional)
# transaction_2(sync) : FREDDY(optional) -> FRESHSERVICE -> FRESHCHANNEL
# transaction_1 + transaction_2 => makes the flow async
# below is for transaction_1

module ServiceBot
  module Channel
    class MessageController < ServiceBot::Channel::BaseController
      def message
        event[:handler].new(**handler_params).call
        head :accepted
      end

      private

      def handler_params
        { params: params, application: WorkspaceStrategies::Helpers::ServiceBot.fetch(:current_tenant, installed_application, params) }
      end
    end
  end
end
