# frozen_string_literal: true
module ServiceBot
  module Channel
    class ServiceBotController < ServiceBot::ApplicationController
      include ServiceBotConcern
      SERVICE_BOT_APPS = { slack: :service_bot_slack }.with_indifferent_access
      def destroy
        # TODO: This endpoint will be removed once the Channel team removes it from the webhook configuration.
        head :no_content
      end

      private

      def installed_application
        @installed_application ||= current_account.installed_app_data(SERVICE_BOT_APPS[params[:application]]) if SERVICE_BOT_APPS[params[:application]]
      end
    end
  end
end
