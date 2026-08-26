# frozen_string_literal: true
module InstanceManagement
  module ExportHelperMethods
    def update_export_config_set_status(config_set, s_account = Account.current)
      return if config_set.blank?
      Sharding.select_shard_of(s_account.id) do
        s_account.make_current
        update_current_user(s_account, config_set.updated_by)

        status = calculate_status(config_set)
        config_set.update(status: status)
      end
    end

    private

    def update_current_user(s_account, updated_by)
      # safe navigation is added to handle case if user is deleted meanwhile syncing
      s_account.all_users.find_by(id: updated_by)&.make_current
    end

    def calculate_status(config_set)
      item_count = config_set.config_set_items.group(:status).count
      completed_item_count = item_count['completed'].to_i
      failed_item_count = item_count.reject { |key, _| key.eql?('completed') || key.nil? }.values.sum
      status = InstanceManagement::ConfigSet.statuses[:completed]
      if failed_item_count.positive? && completed_item_count.positive?
        status = InstanceManagement::ConfigSet.statuses[:partially_failed]
      elsif failed_item_count.positive?
        status = InstanceManagement::ConfigSet.statuses[:failed]
      end
      status
    end
  end
end
