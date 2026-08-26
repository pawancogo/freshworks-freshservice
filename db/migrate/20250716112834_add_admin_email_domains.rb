# frozen_string_literal: true

class AddAdminEmailDomains < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard_name|
      Sharding.run_on_replica do
        Rails.logger.info("Running on shard #{shard_name}")
        AccountIterator.each({ conditions: { mode: AccountConstants::ACCOUNT_MODES[:msp] } }) do |account|
          begin
            account.technicians.includes(:workspace_privileges).find_each(batch_size: ApiConstants::MAX_BULK_ITEMS) do |user|
              next unless user.play_god_admin?

              BaseRedis.sadd(Redis::RedisKeys.key(:admin_email_domains, account.id), user.email_domain)
            end
          rescue => e
            Rails.logger.error("Error while adding email domain to redis for account #{account.id} - #{e.message}")
          end
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard_name|
      Sharding.run_on_replica do
        Rails.logger.info("Running on shard #{shard_name}")
        AccountIterator.each({ conditions: { mode: AccountConstants::ACCOUNT_MODES[:msp] } }) do |account|
          begin
            BaseRedis.del(Redis::RedisKeys.key(:admin_email_domains, account.id))
          rescue => e
            Rails.logger.error("Error while removing redis key for account #{account.id} - #{e.message}")
          end
        end
      end
    end
  end
end
