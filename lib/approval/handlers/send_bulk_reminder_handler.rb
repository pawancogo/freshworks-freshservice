# frozen_string_literal: true
module Approval
  module Handlers
    class SendBulkReminderHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.send_bulk_reminder(request_params)
      end

      private

      def request_params
        {
          id: parent_obj.id,
          type: parent_obj.class.to_s
        }
      end
    end
  end
end
