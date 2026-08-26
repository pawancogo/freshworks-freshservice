# frozen_string_literal: true
module Asset::DuplicateProcessHandler
  private

  def managed_ci_redis_set
    # Redis set that holds the managed assets and the respective redis operation to avoid duplicate processing
    @redis_set ||= Redis::RedisKeys.key(:managed_asset_transactions, Account.current.id)
  end

  def process_identifier(redis_action)
    "#{display_id}:#{redis_action}"
  end

  def discard_duplicate_process
    # capture duplicate process at the validation
    redis_action = managed_ci_transition
    return if redis_action.nil? || !is_others_redis_sismember?(managed_ci_redis_set, process_identifier(redis_action))
    handle_race_condition(redis_action)
  end

  def push_ci_process_to_set
    redis_action = managed_ci_transition
    return if redis_action.nil?
    @managed_ci_operation = process_identifier(redis_action)
    is_unique_member = $redis_others.sadd(managed_ci_redis_set, @managed_ci_operation)
    handle_race_condition(redis_action) if !is_unique_member || update_outdated?
    $redis_others.expire(managed_ci_redis_set, 86400) # TTL - 24 hours
  end

  def update_outdated?
    # to avoid updating an out-dated data due to race
    obj_from_db = Account.current.config_items.find(id) rescue nil
    return false if obj_from_db.nil?
    obj_from_db.updated_at.to_i > updated_at.to_i
  end

  def remove_ci_process_from_set
    return unless @managed_ci_operation
    remove_other_smember(managed_ci_redis_set, @managed_ci_operation)
  end

  def handle_race_condition(redis_action)
    Rails.logger.tagged("RedisManagedAssetsCount") { Rails.logger.error "Race condition observed for account: #{ Account.current.id }, display_id: #{ display_id } operation: #{ redis_action }" }
    errors.add(:base, I18n.t('activerecord.errors.messages.duplicate_record'))
    raise ActiveRecord::Rollback
  end
end
