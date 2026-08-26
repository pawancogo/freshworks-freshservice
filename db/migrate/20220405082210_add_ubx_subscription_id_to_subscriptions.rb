# frozen_string_literal: true
class AddUbxSubscriptionIdToSubscriptions < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    begin
      # Default is NULL until every subscription is moved to UBX
      query = 'ALTER TABLE subscriptions ADD COLUMN ubx_subscription_id varchar(255), 
                     add unique index index_subscriptions_on_account_id_and_ubx_subscription_id(account_id, ubx_subscription_id);'
      MigrationTemplates.execute!('alter_table', sql: query)
    rescue => e
      puts "Exception Occurred #{e.message}"
    end
  end

  def self.down
    begin
      query = 'ALTER TABLE subscriptions DROP COLUMN ubx_subscription_id, drop index index_subscriptions_on_account_id_and_ubx_subscription_id;'
      MigrationTemplates.execute!('alter_table', sql: query)
    rescue => e
      puts "Exception Occurred #{e.message}"
    end
  end
end
