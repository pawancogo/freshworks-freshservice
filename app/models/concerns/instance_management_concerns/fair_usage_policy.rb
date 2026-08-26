# frozen_string_literal: true
module InstanceManagementConcerns
  module FairUsagePolicy
    extend ActiveSupport::Concern

    included do
      attr_accessor :persist_changes
      before_validation :check_limit, on: [:create, :update]
      after_create_commit :increment_fup_counter
      after_update_commit :handle_counter, if: -> { has_attribute?(:deleted) }
      after_destroy_commit :decrement_fup_counter
    end

    module ClassMethods
      def current_limit
        return unless Account.current.cloned_account?
        new_instance = new

        limit = new_instance.safe_send(:fetch_limit)
        log_limit_info('CLONED_ACCOUNT_ALLOWED_FUP_LIMIT', limit)

        current_count = $redis_others.get(new_instance.safe_send(:counter_key))
        log_limit_info('CLONED_ACCOUNT_USED_FUP_LIMIT', current_count)
      end

      def log_limit_info(log_key, limit)
        Rails.logger.info("#{log_key}: Account Id: #{Account.current.id} = #{limit}")
      end
    end

    private

    def check_limit
      return unless Account.current.cloned_account?
      self.persist_changes = changes
      return if skip_check_limit?

      limit = $redis_others.get(limit_key) || default_fup_limit

      return false unless limit
      return true if below_limit?(limit)

      log_limit_reached_and_abort
    end

    def increment_fup_counter(is_updated = false)
      return unless Account.current.cloned_account?

      return if is_updated && non_restore?

      current_count = $redis_others.get(counter_key)
      unless current_count
        BaseRedis.set_key(counter_key, 1)
      else
        $redis_others.incr(counter_key)
      end
    end

    def handle_counter
      return unless Account.current.cloned_account? && deleted_previously_changed?

      if deleted?
        decrement_fup_counter(false) # false here represent hard delete is false
      else
        increment_fup_counter(true) # true here represent is_updated true
      end
    end

    def decrement_fup_counter(hard_delete = true)
      return unless Account.current.cloned_account?

      return if hard_delete && has_attribute?(:deleted) && deleted?

      current_count = $redis_others.get(counter_key)
      return if current_count.blank? || current_count.to_i.zero?

      $redis_others.decr(counter_key)
    end

    def limit_key
      Redis::RedisKeys::FUP_LIMIT % { account_id: Account.current.id, model_name: mod_name }
    end

    def counter_key
      Redis::RedisKeys::FUP_COUNTER % { account_id: Account.current.id, model_name: mod_name }
    end

    def default_fup_limit
      # Implement the default FUP limit logic here
    end

    def fetch_limit
      limit = $redis_others.get(limit_key) || default_fup_limit
      limit
    end

    def current_model_count
      if has_attribute?(:deleted)
        self.class.where(deleted: false).count
      else
        self.class.count
      end
    end

    def mod_name
      self.class.name.gsub('::', '_').downcase
    end

    def non_restore?
      !persist_changes.key?(:deleted) || (persist_changes.key?(:deleted) && deleted? && has_attribute?(:deleted))
    end

    def skip_check_limit?
      !new_record? && non_restore?
    end

    def below_limit?(limit)
      current_count = $redis_others.get(counter_key) || current_model_count
      current_count.to_i < limit.to_i
    end

    def log_limit_reached_and_abort
      Rails.logger.info("CLONED_ACCOUNT_FUP_LIMIT #{Account.current&.id} #{mod_name}: FUP LIMIT reached")
      errors.add(:max_limit_reached, I18n.t('activerecord.errors.models.instance_management.fup_max_limit_reached', model_name: mod_name))
      throw(:abort)
    end
  end
end
