# frozen_string_literal: true
class CmdbRequetsCleanup < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    Sharding.run_on_all_shards do |shard_name|
      begin
        Rails.logger.info("CmdbRequetsCleanup for shard: #{shard_name}")
        AccountIterator.each(joins: :subscription, conditions: ['subscriptions.state IN (?)', %w(free trial active suspended)]) do |account|
          cleanup_fulfilled_consumable_associations(account)
          cleanup_all_the_other_associations(account)
        end
      rescue => e
        Rails.logger.error("CmdbRequetsCleanup failed for shard: #{shard_name}, Message: #{e.message}, Backtrace: #{e.backtrace.join("\n")}")
      end
    end
  end

  def self.cleanup_fulfilled_consumable_associations(account)

    # integer_cr_01 is always not null for consumable fulfillment
    query = "SELECT min(id), sum(integer_cr_01), requestable_type, requestable_id, item_type, item_id
              FROM cmdb_requests
              WHERE account_id = #{account.id} AND item_type = 1 AND integer_cr_01 IS NOT NULL
              GROUP BY requestable_type, requestable_id, item_type, item_id
              HAVING count(*) > 1"
    ActiveRecord::Base.connection.execute(query).each do |res|
      remove_records_except_the_first(res, account)
      update_the_first_record(res, account)
    end
  end

  def self.update_the_first_record(res, account)

    # the association created very first will be retained
    very_first_association = account.cmdb_requests.find(res[0])
    Rails.logger.info("Min request ID: #{res[0]}, Count: #{res[1]}, Requestable ID: #{res[3]}, Item ID: #{res[5]}")

    # the total count is updated to the very first association created.
    very_first_association.integer_cr_01 = res[1]
    Rails.logger.error("Errored while updating count: #{very_first_association.inspect}") unless very_first_association.save
  end

  def self.remove_records_except_the_first(res, account)
    account.cmdb_requests.where("requestable_type = 'Helpdesk::Ticket' AND requestable_id = ? AND item_type = 1 AND item_id = ? AND id != ? AND integer_cr_01 IS NOT NULL", res[3], res[5], res[0]).order(id: :asc).each do |d|

      # removing all the other associations for the same combination
      d.destroy
      Rails.logger.error("Errored while removing request: #{d.inspect}") unless d.destroyed?
    end
  end

  def self.cleanup_all_the_other_associations(account)
    query = "SELECT min(id), requestable_type, requestable_id, item_type, item_id
              FROM cmdb_requests
              WHERE account_id = #{account.id} AND integer_cr_01 IS NULL
              GROUP BY requestable_type, requestable_id, item_type, item_id
              HAVING count(*) > 1"
    ActiveRecord::Base.connection.execute(query).each do |r|

      # removing all the associations created except the one that is created very first for the same combination
      account.cmdb_requests.unscoped.where('account_id = ? AND requestable_type = ? AND requestable_id = ? AND item_type = ? AND item_id = ? AND id != ? AND integer_cr_01 IS NULL', account.id, r[1], r[2], r[3], r[4], r[0]).order(id: :asc).each do |d|
        d.destroy!
      end
    end
  end
end
