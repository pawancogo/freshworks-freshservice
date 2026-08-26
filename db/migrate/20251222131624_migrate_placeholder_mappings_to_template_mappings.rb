# frozen_string_literal: true

class MigratePlaceholderMappingsToTemplateMappings < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each do |account|
        begin
          account.make_current
          migrate_account_placeholder_mappings(account)
          Rails.logger.info("Migrated placeholder_mappings to template_field_mappings for accountId #{account.id}")
        rescue => e
          Rails.logger.error("Failed to migrate placeholder_mappings for accountId #{account.id} on shard #{shard}: #{e.message}\n#{e.backtrace.join("\n")}")
        end
      end
    end
  end

  def self.down
    Sharding.run_on_all_shards do |shard|
      AccountIterator.each do |account|
        begin
          account.make_current
          revert_account_template_field_mappings(account)
          Rails.logger.info("Reverted template_field_mappings for accountId #{account.id}")
        rescue => e
          Rails.logger.error("Failed to revert template_field_mappings for accountId #{account.id} on shard #{shard}: #{e.message}\n#{e.backtrace.join("\n")}")
        end
      end
    end
  end

  private

  def self.migrate_account_placeholder_mappings(account)
    Catalog::Item.where(account_id: account.id).where.not(configs: [nil, '']).find_in_batches(batch_size: 100) do |batch|
      batch.each do |item|
        next if item.configs.blank?

        begin
          placeholder_mappings = item.configs['placeholder_mappings']
          next if placeholder_mappings.blank? || item.configs['template_field_mappings'].present?
          new_format_mappings = item.build_template_field_mappings(placeholder_mappings, from_placeholder_format: true)
          next if new_format_mappings.empty?
          
          item.configs['template_field_mappings'] = new_format_mappings
          item.update_column(:configs, item.configs.to_json)
        rescue JSON::ParserError, StandardError => e
          Rails.logger.error("Error migrating catalog_item #{item.id} (account_id: #{item.account_id}): #{e.message}")
          next
        end
      end
    end
  end

  def self.revert_account_template_field_mappings(account)
    Catalog::Item.where(account_id: account.id).where.not(configs: [nil, '']).find_in_batches(batch_size: 100) do |batch|
      batch.each do |item|
        next if item.configs.blank?

        begin
          next unless item.configs['template_field_mappings'].present?
          item.configs.delete('template_field_mappings')
          item.update_column(:configs, item.configs.to_json)
        rescue JSON::ParserError, Psych::SyntaxError, StandardError => e
          Rails.logger.error("Error reverting catalog_item #{item.id} (account_id: #{item.account_id}): #{e.message}")
          next
        end
      end
    end
  end
end
