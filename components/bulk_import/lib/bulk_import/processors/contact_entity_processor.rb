# frozen_string_literal: true

module BulkImport
  module Processors
    class ContactEntityProcessor
      def initialize(args)
        @payload_json = args[:payload_json]
        @account_id = args[:account_id]
        @user_id = args[:user_id]
        @bulk_action_name = args[:bulk_action_name]
      end

      def process_entity
        ::BulkApiContactsController.new.run_action(@payload_json, @account_id, @user_id, @bulk_action_name)
      end
    end
  end
end
