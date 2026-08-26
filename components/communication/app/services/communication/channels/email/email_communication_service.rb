# frozen_string_literal: true
module Communication
  module Channels
    module Email
      class EmailCommunicationService < ApplicationService
        include EmberCloudFilesHelper
        attr_reader :params

        def initialize(params)
          @params = params
        end

        def call
          response = CommunicationCreateService.call(params: params)
          if response.success?
            enqueue_email_delivery_worker(communication_id: response.item.id)
            response.item = CommunicationMessageBlueprint.render_as_hash(response.item, view: view_name, root: root_name, channel_type: Communication::Constants::EMAIL_CHANNEL_TYPE)
          end

          response
        end

        private

        def view_name
          private_api? ? :email_show_or_create : :email_show_or_create_public
        end

        # TODO: Remove once the private API and UI are updated to use the communication root name.
        def root_name
          private_api? ? :communications : :communication
        end

        def enqueue_email_delivery_worker(communication_id:)
          SidekiqWorker.enqueue(EmailCommunicationDeliveryWorker, { id: communication_id })
        end
      end
    end
  end
end
