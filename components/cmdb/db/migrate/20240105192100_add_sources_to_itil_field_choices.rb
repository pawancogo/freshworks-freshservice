# frozen_string_literal: true
class AddSourcesToItilFieldChoices < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do
      AccountIterator.each(select: [:id, :name], joins: [:features], conditions: ['features.type = ?', 'CmdbFeature']) do |account|
        begin
          Cmdb::CmdbHelper::AUTHORS_LABEL.values.each_with_index do |author, index|
            Cmdb::ConfigItemSource.create!(value: author, default: 1, position: index + 1, visible: 1)
          end
        rescue => e
          Rails.logger.error("Error occurred while creating asset sources for the account - #{account.id}. Error: #{e.inspect}")
          raise e
        end
      end
    end
  end
end
