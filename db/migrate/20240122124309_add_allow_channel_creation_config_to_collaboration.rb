class AddAllowChannelCreationConfigToCollaboration < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each do |account|
        begin
          if ::Config.collaboration.present? && !::Config.collaboration.config.dig(:ms_teams).has_key?(:allow_channel_creation)
            ::Config.collaboration.config.dig(:ms_teams).merge!({allow_channel_creation: true})
            ::Config.collaboration.save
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
          if ::Config.collaboration.present? && ::Config.collaboration.config.dig(:ms_teams).has_key?(:allow_channel_creation)
             ::Config.collaboration.config.dig(:ms_teams).delete(:allow_channel_creation)
             ::Config.collaboration.save
          end
        rescue => e
          Rails.logger.error("Failed for account - #{account.id}, message - #{e.message}")
        end
      end
    end
  end
end
