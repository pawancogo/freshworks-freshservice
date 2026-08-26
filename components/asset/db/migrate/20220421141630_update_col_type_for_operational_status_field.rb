# frozen_string_literal: true
class UpdateColTypeForOperationalStatusField < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    AccountIterator.each(select: [:id, :name], includes: [:features], batch_size: 500) do |account|
      if account.features.cmdb? || BaseRedis.sorted_key_exists(Itil::RedisKeys::FEATURE_DATA_DROP, account.id)
        field = Cmdb::CiTypeField.find_by(field_type: 'default_operational_status')
        Rails.logger.info("Operational Status field already set or not found for account: #{account.id}") && next if field.blank? || field.col_type.eql?('text')
        field.col_type = 'text'
        Rails.logger.info("Column type updated as text for Operational Field for the account - #{account.id}") if field.save
      end
    end
  end
end
