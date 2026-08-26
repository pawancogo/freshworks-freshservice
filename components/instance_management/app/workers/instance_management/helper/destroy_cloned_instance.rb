# frozen_string_literal: true
module InstanceManagement
  module Helper
    class DestroyClonedInstance
      include FreshdeskCore::Model
      include Account::PayloadHelper

      attr_accessor :account_id

      def initialize(params)
        self.account_id = params[:account_id]
      end

      def perform
        Sharding.select_shard_of(account_id) do
          account = Account.fetch_by_id(account_id).make_current
          send_account_destroy_payload(account)
          perform_destroy(account)
        end
      end
    end
  end
end
