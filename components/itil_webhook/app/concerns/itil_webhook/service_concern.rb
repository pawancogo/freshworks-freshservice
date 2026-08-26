# frozen_string_literal: true
module ItilWebhook
  module ServiceConcern
    extend ActiveSupport::Concern

    included do
      def tracking_options
        {
          message_uuid: @service_params[:message_uuid],
          client_ip: @service_params[:client_ip]
        }
      end
    end
  end
end
