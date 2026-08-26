# frozen_string_literal: true
class AddDiscoverySecretsToServiceAuthentications < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each(select: [:id, :name], joins: [:features], conditions: ['features.type = ?', 'CmdbFeature']) do |account|
        begin
          account.make_current
          %w(probe agent).each do |type|
            account.service_authentications.create(service_type: type, secret: SecureRandom.uuid)
          end
        rescue => e
          Rails.logger.error("Error occurred while creating secrets for the account - #{account.id}. Error: #{e.inspect}")
        end
      end
    end
  end
end
