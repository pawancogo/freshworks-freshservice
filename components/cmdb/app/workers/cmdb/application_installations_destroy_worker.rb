# frozen_string_literal: true

class Cmdb::ApplicationInstallationsDestroyWorker < BaseWorker
  sidekiq_options queue: :destroy_cmdb_config_items

  include Cmdb::ApplicationInstallationDestroyHelper

  def perform(args)
    return if !args[:config_item_id]
    conditions = ActiveRecord::Base.send(:sanitize_sql_array, ['account_id = ? and config_item_id = ?', Account.current.id, args[:config_item_id]])
    bulk_delete_installations(conditions)
  end
end
