# frozen_string_literal: true

module Central
  class SyncStatus
    attr_reader :job_id, :account_id, :entity, :status, :records_processed, :last_model_id

    def initialize(args)
      args.symbolize_keys!
      @job_id = args[:job_id]
      @account_id = args[:account_id]
      @entity = args[:entity]
      @status = args[:status] || 'SCHEDULED'
      @records_processed = args[:records_processed] || 0
      @last_model_id = args[:last_model_id]
    end

    def complete
      @status = 'COMPLETED'
      persist
    end

    def error
      @status = 'ERROR'
      persist
    end

    def update_progress(records_processed:, last_model_id:)
      @status = 'IN_PROGRESS'
      @records_processed = records_processed
      @last_model_id = last_model_id
      persist
    end

    def self.fetch(job_id)
      stat = newrelic_begin_rescue do
        $redis_others.get(Itil::RedisKeys::CENTRAL_SYNC_STATUS % {account_id: Account.current.id, job_id: job_id})
      end
      return nil unless stat
      new(JSON.parse(stat))
    end

    def persist
      redis_key = Itil::RedisKeys::CENTRAL_SYNC_STATUS % {account_id: account_id, job_id: job_id}
      newrelic_begin_rescue do
        $redis_others.set(redis_key, to_json)
        $redis_others.expire(redis_key, 7.days.to_i)
      end
    end
  end
end
