# frozen_string_literal: true
class DataMigrationStatus
  include DataMigrationConstants
  attr_reader :job_id, :status, :total, :completed, :failed, :stopped, :module, :target_workspace

  def initialize(args)
    args.symbolize_keys!
    @job_id = args[:job_id]
    @status = args[:status] || MIGRATION_STATUS[:scheduled]
    @total = args[:total] || 0
    @completed = args[:completed] || 0
    @failed = args[:failed] || 0
    @stopped = args[:stopped] || false
    @module = args[:module]
    @target_workspace = args[:target_workspace]
  end

  def migration_key
    Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id }
  end

  def complete
    @status = MIGRATION_STATUS[:completed]
    persist
  end
  def error
    increment_failure_counter
    purge
  end
  def migration_key_failure_counter
    Itil::RedisKeys::WS_DATA_MIGRATION_FAILURE_COUNTER % { account_id: Account.current.id }
  end
  def increment_failure_counter
    newrelic_begin_rescue do
      count = $redis_others.incr(migration_key_failure_counter)
      $redis_others.expire(migration_key_failure_counter, FAILURE_WINDOW) if count == 1
    end
  end

  def stop
    @stopped = true
    persist
  end

  def update_progress(completed, failed)
    @status = MIGRATION_STATUS[:in_progress]
    @completed = completed
    @failed = failed
    persist
  end

  def self.fetch
    stat = newrelic_begin_rescue do
      $redis_others.get(Itil::RedisKeys::WS_DATA_MIGRATION % { account_id: Account.current.id })
    end
    return nil unless stat
    new(JSON.parse(stat))
  end

  def persist
    newrelic_begin_rescue do
      $redis_others.set(migration_key, to_json)
      $redis_others.expire(migration_key, 7.days.to_i)
    end
  end

  def purge
    newrelic_begin_rescue do
      $redis_others.del(migration_key)
    end
  end

  def percentage
    (total == 0) ? 0 : ( (completed.to_f + failed.to_f) / total ) * 100
  end
end
