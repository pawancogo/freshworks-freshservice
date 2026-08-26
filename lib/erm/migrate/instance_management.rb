# frozen_string_literal: true
module Erm
  module Migrate
    class InstanceManagement
      def self.execute!(args = {})
        curr_account = Account.current
        curr_account.system_user_from_cache.make_current
        Rails.logger.info("Instance Management is already enabled for : #{curr_account.id}") && return if curr_account.instance_management_enabled?
        ::InstanceManagement::ClonedInstance.create_default_instance
      end
    end
  end
end
