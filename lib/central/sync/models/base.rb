# frozen_string_literal: true

class Central::Sync::Models::Base
  include Central::Sync::Constants
  attr_reader :job_id, :model, :created_at, :updated_at, :id

  def initialize(args)
    @job_id = args[:job_id]
    @model = args[:model]
    @meta = args[:meta]
    @id = args[:id]
    @sqs_push = PIPELINE[1...3].include?(args[:pipeline])
    @central_push = [PIPELINE[0], PIPELINE[2]].include?(args[:pipeline])
    @primary_key_offset = args[:primary_key_offset] || 0
    @created_at = parse_date(args[:created_at])
    @updated_at = parse_date(args[:updated_at])
  end

  def sync
    return unless ready_to_process?
    max_batch_limit = BaseRedis.get_key(redis_key(MAX_BATCH_LIMIT_KEY)).to_i
    records_to_be_processed = total_records(max_batch_limit)

    begin
      set_redis(records_to_be_processed)
      process_records(max_batch_limit)
    rescue => e
      Rails.logger.error "Exception in processing central sync for job_id: [#{job_id}], account: [#{Account.current.id}], #{e.message}, #{e.backtrace.join("\n")}"
      NewRelic::Agent.notice_error(e, {account_id: Account.current.id})
      Central::SyncStatus.fetch(job_id)&.error
    ensure
      reset_redis(records_to_be_processed)
    end

  end

  private

  def scoper
    Account.current.send(association)
  end

  def central_options
    @options ||= construct_central_options(model)
  end

  def construct_central_options(model)
    {payload_type: "#{model}_sync", meta: @meta, re_sync: true}
  end

  # return name of account association. Should respond to Account.current.send(:association)
  def association
    raise StandardError.new("association not implemented in #{self.class.name}")
  end

  # construct appropriate where query conditions for each model
  def query_conditions
    conditions = []
    self.class::FILTER_ATTRIBUTES.each do |operator, attribute_map|
      attribute_map.each do |attribute, table|
        value = send(attribute)
        next if value.blank?
        case operator
        when :between
          conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" #{table}.#{attribute} BETWEEN ? AND ?", value[:start], value[:end]])
        when :in
          conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" #{table}.#{attribute} IN (?)", value])
        when :equals
          conditions << ActiveRecord::Base.send(:sanitize_sql_array, [" #{table}.#{attribute} = ?", value])
        end
      end
    end
    conditions.join(' AND ')
  end

  def join_tables
    []
  end

  def parse_date(date)
    return nil if date.blank?
    {start: Time.find_zone('UTC').parse(date['start']).to_fs(:db),
     end: Time.find_zone('UTC').parse(date['end']).to_fs(:db)}
  end

  def redis_key(key)
    Redis::RedisKeys.key(:central_resync_objects, key)
  end

  def process_records(max_batch_limit)
    status = Central::SyncStatus.fetch(job_id)
    records_processed = 0
    scoper.where(query_conditions).joins(join_tables)
        .find_in_batches(start: @primary_key_offset, batch_size: 300) do |entities|
      entities.each do |entity|
        @central_push && push_to_central_v2(entity)
        @sqs_push && push_to_sqs(entity)
      end
      records_processed += processed_records_count(entities)
      status&.update_progress(last_model_id: entities.last.id, records_processed: records_processed)
      Rails.logger.info "[Sync] Process jid: [#{job_id}] - m: #{model} id: #{entities.last.id}, ct: #{records_processed}"
      break if records_processed >= max_batch_limit
    end
    status&.complete
  end

  def processed_records_count(entities)
    entities.size
  end

  def push_to_central_v2(entity)
    entity.send(:push_to_central_v2, entity.collect_properties_v2(central_options))
  end

  def push_to_sqs(entity)
  end

  def ready_to_process?
    if BaseRedis.get_key(redis_key(CURRENT_OBJECTS_KEY)).to_i > BaseRedis.get_key(redis_key(ACROSS_LIMIT_KEY)).to_i
      new_job_id = SidekiqWorker.enqueue_at(5.minutes.from_now, Central::SyncWorker, instance_values)
      Rails.logger.info "Rescheduled job_id: [#{job_id}] 5 minutes from now with new_job_id: [#{new_job_id}]"
      return false
    end
    true
  end

  def set_redis(records_to_be_processed)
    BaseRedis.set_key(redis_key(job_id), records_to_be_processed)
    BaseRedis.set_key(redis_key(CURRENT_OBJECTS_KEY), BaseRedis.get_key(redis_key(CURRENT_OBJECTS_KEY)).to_i + records_to_be_processed)
  end

  def reset_redis(records_processed)
    BaseRedis.set_key(redis_key(CURRENT_OBJECTS_KEY), BaseRedis.get_key(redis_key(CURRENT_OBJECTS_KEY)).to_i - records_processed)
    BaseRedis.remove_key(redis_key(job_id))
  end

  def total_records(max_batch_limit)
    records_to_be_processed = scoper.where(query_conditions).joins(join_tables).size
    [records_to_be_processed, max_batch_limit].min
  end
end
