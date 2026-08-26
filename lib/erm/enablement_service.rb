# frozen_string_literal: true
module Erm
  class EnablementService
    def perform(args)
      @args = args
      @enable = args[:enable]
      @level = args[:level]
      @plans = args[:plans]
      @features = args[:features]
      sync_erm_flags
    end

    private

    attr_reader :enable, :features, :level, :plans, :shards, :account_offset, :args

    DEFAULT_ACCOUNT_LIMIT = 300
    PLAN_ID_BY_NAME = {
      pro: 13,
      enterprise: 14
    }.freeze
    private_constant :DEFAULT_ACCOUNT_LIMIT, :PLAN_ID_BY_NAME

    def sync_erm_flags
      return if enable.nil?

      if level.eql?('plan')
        @shards = args[:shards] || Sharding.all_shards.deep_dup
        @account_offset = args[:account_offset] || 0
        erm_sync_for_plan
      elsif level.eql?('account')
        erm_sync_for_current_account
      end
    end

    def erm_sync_for_plan
      current_shard = shards.first
      account_count = 0
      Sharding.run_on_shard(current_shard) do
        AccountIterator.each(joins: [:subscription], includes: [:account_additional_settings], conditions: ['subscriptions.subscription_plan_id in(?) and subscriptions.account_id > ?', subscription_plan_ids, account_offset]) do
          erm_sync_for_current_account # current account will be set by AccountIterator
          account_count += 1
          return if update_offset_and_requeue(current_account.id, account_count)
        rescue => e
          Rails.logger.error "[#{module_name}-ERM-Failed] Account: #{current_account.id}, Error: #{e.message}, Backtrace: #{e.backtrace&.join("\n")}"
        end
        Rails.logger.info "[#{module_name}-ERM] Finished for: #{current_shard}"
        shift_shard_and_enqueue
      end
    end

    def subscription_plan_ids
      plans.map { |plan| PLAN_ID_BY_NAME[plan.downcase.to_sym] }.flatten.compact
    end

    def shift_shard_and_enqueue
      shards.shift
      Rails.logger.info "[#{module_name}-ERM] ERM completed for following features: #{features}" and return if shards.empty?
      sync_worker.global_enqueue(enable: enable, level: level, plans: plans, features: features, shards: shards)
      Rails.logger.info "[#{module_name}-ERM] Requeuing with shards: #{shards}"
    end

    def update_offset_and_requeue(last_account_id, account_count)
      return false if account_count < DEFAULT_ACCOUNT_LIMIT

      sync_worker.global_enqueue(enable: enable, level: level, plans: plans, features: features, shards: shards, account_offset: last_account_id)
      Rails.logger.info "[#{module_name}-ERM] Updated ERM till account: #{current_account.id}, Requeuing from account:: #{current_account.id}"
      true
    end

    def erm_sync_for_current_account
      features.each do |feature|
        raise "Invalid account type for #{feature} for account #{current_account.id} of type #{current_account.mode}" unless Erm.check_account_type?(feature, current_account.mode)
      end

      enable ? enable_temp_flag : clear_temp_flag
      execute_sync(args) if sync_with_service?
    rescue => e
      Rails.logger.error "[#{module_name}-ERM-Failed] Account: #{current_account.id}, Error: #{e.message}, Backtrace: #{e.backtrace&.join("\n")}"
    end

    def enable_temp_flag
      features.each do |feature|
        return if current_account.public_send("#{feature}?")

        current_account.public_send("enable_#{feature}!")
        Rails.logger.info "[#{module_name}-ERM] #{feature} flag enabled for account:#{current_account.id}"
      end
    end

    def clear_temp_flag
      features.each do |feature|
        return unless current_account.public_send("#{feature}?")

        current_account.public_send("clear_#{feature}!")
        Rails.logger.info "[#{module_name}-ERM] #{feature} flag cleared for account:#{current_account.id}"
      end
    end

    def sync_worker
      raise NotImplementedError
    end

    def execute_sync(_args = {})
      raise NotImplementedError
    end

    def sync_with_service?
      raise NotImplementedError
    end

    def module_name
      raise NotImplementedError
    end

    def current_account
      Account.current
    end
  end
end
