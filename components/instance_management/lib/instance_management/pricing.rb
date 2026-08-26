# frozen_string_literal: true

module InstanceManagement
  class Pricing
    include InstanceManagement::Constants

    def upgrade(cloned_limit)
      set_redis_key(cloned_limit)
    end

    def removal
      Account.current.cloned_instances.scheduled_for_deletion.each { |acc| acc.soft_delete }
      delete_on_removal
      prod_instance = Account.current.cloned_instances.detect(&:production?)
      updated_additional_data = prod_instance.additional_data.except('allowed_instance_limit')
      prod_instance.update(additional_data: updated_additional_data.presence)
      $redis_others.del(redis_key)
    end

    def downgrade(count)
      update_additional_data(:remove, count, true)
      soft_delete_excess_accounts
    end

    def schedule_downgrade(scheduled_time, diff)
      enqueue_deletion_job(scheduled_time, diff)
    end

    private

    def set_redis_key(quantity)
      redis_count = $redis_others.get(redis_key).to_i
      prod_instance = Account.current.cloned_instances.detect(&:production?)

      if prod_instance&.additional_data.nil? || redis_count.zero?
        res = quantity.to_i + InstanceManagement::ClonedInstance::CLONED_LIMIT
        update_additional_data(:add, res, true)
      else
        update_redis_and_db_counts(quantity, redis_count)
      end
    end

    def delete_on_removal
      count = 0
      Account.current.cloned_instances.other_active_instances.reload.order(id: :asc).each do |acc|
        count += 1 and next if count == 0
        acc.soft_delete
      end
    end

    def update_redis_and_db_counts(quantity, redis_count)
      prod_instance = Account.current.cloned_instances.detect(&:production?)
      quantity = quantity.to_i
      return unless update_additional_data(:add, quantity)
      updated_count = prod_instance.additional_data['allowed_instance_limit']
      $redis_others.set(redis_key, updated_count) if updated_count > redis_count
      dequeue_deletion_job(quantity)
    end

    def enqueue_deletion_job(scheduled_time, count)
      update_additional_data(:remove, count)
      allowed_instance_limit = Account.current.cloned_instances.detect(&:production?).additional_data['allowed_instance_limit'].to_i
      total_accounts = Account.current.cloned_instances.other_active_instances.count
      scheduled_for_deletion = Account.current.cloned_instances.scheduled_for_deletion.count
      return if total_accounts <= allowed_instance_limit
      Account.current.cloned_instances.other_active_instances.order(id: :desc).not_scheduled_for_deletion.take(total_accounts - scheduled_for_deletion - allowed_instance_limit).each { |im_acc| im_acc.enqueue_soft_delete }
    end

    def dequeue_deletion_job(instance_count)
      instance_accounts = Account.current.cloned_instances.scheduled_for_deletion.sort_by { |obj| obj.id }.take(instance_count)
      return if instance_accounts.blank?
      instance_accounts.each(&:dequeue_soft_delete)
    end

    def soft_delete_excess_accounts
      redis_count = $redis_others.get(redis_key).to_i
      total_accounts = Account.current.cloned_instances.other_active_instances.count
      return unless redis_count < total_accounts
      scheduled_for_deletion = Account.current.cloned_instances.scheduled_for_deletion.sort_by { |obj| -obj.id }
      if scheduled_for_deletion.present?
        scheduled_for_deletion.take(total_accounts - redis_count).each { |excess_account| excess_account.soft_delete }
      else
        excess_accounts = Account.current.cloned_instances.other_active_instances.order(id: :desc).not_scheduled_for_deletion.take(total_accounts - redis_count)
        excess_accounts.each { |excess_account| excess_account.soft_delete }
      end
    end

    def update_additional_data(action, count, update_redis = false)
      account = Account.current.cloned_instances.detect(&:production?)
      return unless account
      additional_data = account.additional_data || {}
      allowed_instance_limit = additional_data['allowed_instance_limit'].to_i

      new_count = case action
                  when :add
                    allowed_instance_limit + count
                  when :remove
                    allowed_instance_limit - count
      end

      max_limit = Account.current.subscription.max_cloned_instances_limit || InstanceManagement::Constants::MAX_CLONED_ACCOUNT
      Rails.logger.info("new_count: #{new_count}, max_limit: #{max_limit}")
      return false if new_count < InstanceManagement::ClonedInstance::CLONED_LIMIT || new_count > max_limit

      $redis_others.set(redis_key, new_count) if update_redis

      additional_data['allowed_instance_limit'] = new_count
      account.update(additional_data: additional_data)
    end

    def redis_key
      Redis::RedisKeys::IM_CLONE_LIMIT % { account_id: Account.current.id }
    end
  end
end
