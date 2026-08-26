# frozen_string_literal: true
module Asset
  class BulkAssetDestroy < ApplicationService
    attr_accessor :account

    def initialize(asset_ids)
      @account = Account.current
      @condition = asset_ids.present? ? {id: asset_ids} : {trashed: true}
    end

    def call
      account.config_items.where(@condition).select(:id).find_in_batches(batch_size: 500) do |asset_ids|
        clear_installations(asset_ids)
        clear_relationships(asset_ids)
        drop_assets(asset_ids)
      end
    end

    private

    def drop_assets(asset_ids)
      account.config_items.where(id: asset_ids).find_each do |asset|
        asset.destroy!
      end
    end

    def clear_installations(asset_ids)
      conditions = ActiveRecord::Base.send(:sanitize_sql_array, ['config_item_id in (?) AND account_id = ?', asset_ids, account.id])
      app_ids = Set.new
      account.cmdb_application_installations.where(conditions).find_in_batches(batch_size: 500) do |installations|
        installations.each do |installation|
          installation.bulk_operation = true
          app_ids << installation.application_id
          installation.destroy!
        end
      end
      mark_applications_for_resync(app_ids)
    end

    def clear_relationships(asset_ids)
      conditions = ["((primary_type = 'Cmdb::ConfigItem' AND primary_id IN (?)) OR (secondary_type = 'Cmdb::ConfigItem' AND secondary_id IN (?))) AND account_id = ?", asset_ids, asset_ids, account.id]
      account.ci_relationships.where(conditions).find_in_batches(batch_size: 500) do |relationships|
        relationships.each do |relationship|
          relationship.destroy!
        end
      end
    end

    def mark_applications_for_resync(app_ids)
      return if app_ids.blank?
      app_ids.each_slice(500) do |batch_app_ids|
        ActiveRecord::Base.execute('update cmdb_applications SET is_synced_to_central = 0 where account_id = ? AND id in (?)', current_account.id, batch_app_ids)
      end
      BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, @account.id)
    end
  end
end
