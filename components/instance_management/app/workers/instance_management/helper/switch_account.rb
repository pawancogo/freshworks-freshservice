# frozen_string_literal: true
module InstanceManagement
  module Helper
    class SwitchAccount
      def self.switch_account_and_run(switch_to_account_id, &block)
        begin
          original_account = Account.current
          original_account_id = original_account.id
          original_workspace = Workspace.current
          Sharding.select_shard_of(switch_to_account_id) do
            switched_account = Account.fetch_by_id(switch_to_account_id)
            switched_account.make_current
            ActsAsTenant.current_tenant = Account.current
            return yield(original_account, switched_account)
          end
        ensure
          original_account.make_current
          ActsAsTenant.current_tenant = original_account
          original_workspace&.make_current
        end
      end
    end
  end
end
