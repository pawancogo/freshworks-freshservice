class DropExpiredFeatures < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    begin
      drop_expired_features(['AssetDiscoveryReconcileV2Feature', 'UpdateSerialNoCitrixFeature'])
    rescue => e
      Rails.logger.error "Exception in clearing the Expired Features: #{e.message}"
    end
  end

  def self.drop_expired_features(feature_names)
    Rails.logger.info "CleanupExpiredFeatures - drop_expired_features started : #{feature_names} "
    processed_accounts = {}
    Sharding.run_on_all_shards do
      AccountIterator.each(joins: :features, conditions: ['features.type in (?)', feature_names]) do |account|
        delete_query = "DELETE FROM features WHERE account_id = #{account.id} AND type IN ('#{feature_names.join("', '")}')"
        ActiveRecord::Base.connection.execute(delete_query)
        account.clear_account_features_cache
        processed_accounts[account.id] = true
      end
    end
    puts "Accounts processed: #{processed_accounts.keys}"
    Rails.logger.info "CleanupExpiredFeatures - drop_expired_features completed : #{feature_names} "
  end
end
