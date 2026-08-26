# frozen_string_literal: true
module Approval
  module Handlers
    class SendReminderHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.send_reminder(request_params)
      end

      private

      def request_params
        {
          id: params[:id].to_i,
          approvable_info: {
            id: parent_obj.id,
            type: parent_obj.class.to_s
          }
        }
      end
    end
  end
end
