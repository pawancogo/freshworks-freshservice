class AddSlackConfigToConfigCollaboration < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
           if ::Config.collaboration.present? && !::Config.collaboration.config.has_key?(:slack)
               ::Config.collaboration = ::Config.collaboration.config.merge!({slack: { enabled: true } })
          end
        rescue => e
          Rails.logger.error("Failed for account - #{account.id}, message - #{e.message}")
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          if ::Config.collaboration.present? && ::Config.collaboration.config.has_key?(:slack)
              ::Config.collaboration = ::Config.collaboration.config.except!(:slack)
          end
        rescue => e
          Rails.logger.error("Failed for account - #{account.id}, message - #{e.message}")
        end
      end
    end
  end
end