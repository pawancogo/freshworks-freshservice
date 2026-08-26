# frozen_string_literal: true

module BulkProcessing
  class ExecMethodInBatchesAsync < BulkProcessing::UpdateAllInBatchesAsync
    attr_reader :next_batch_id

    def initialize(current_class, conditions, options = {})
      super(current_class, nil, conditions, options) # Call parent initialize with updates_hash as nil

      @progress_tracker = ProgressTracker.new(
        progress_flag: options[:progress_flag],
        start_id: start_id
      )
    end

    def execute
      @progress_tracker.track_progress

      while (recs_batch = fetch_records_in_batch).present? do
        process_batch(recs_batch)
        break if complete_execution?
        break if capacity_exceeded?
      end

      # If no records were fetched (loop never executed or ended due to empty batch),
      # ensure we mark progress as complete.
      complete_execution? if recs_batch.blank?

      records_count
    end

    private

    def process_batch(recs_batch)
      record_ids, @next_batch_id = calculate_record_ids_and_batch_size(recs_batch)
      push_to_downstream(recs_batch, record_ids)
      add_to_records_count(record_ids.size)
      options[:start_id] = next_batch_id
    end

    def complete_execution?
      return false if next_batch_id
      @progress_tracker.complete_progress
      true
    end

    def capacity_exceeded?
      return false if below_inline_records_capacity?
      enqueue_next_batch_processing(next_batch_id)
      true
    end

    # Override fetch_records_in_batch to ensure ordering by id for proper batch processing
    def fetch_records_in_batch
      current_class.where(conditions).where("#{current_class.table_name}.id >= ?", start_id).reorder(:id).select(select_columns).includes(options[:exec_method_relation]).limit(batch_size + 1)
    end

    # Override enqueue_next_batch_processing to use the correct worker
    def enqueue_next_batch_processing(next_batch_id)
      Rails.logger.info "Inside exec method in batches async: #{current_class.klass.name.to_s} start_id: #{next_batch_id}"
      SidekiqWorker.enqueue(BulkProcessing::ExecMethodInBatches, class_name: current_class.klass.name.to_s, conditions: conditions, options: options.merge(
        {start_id: next_batch_id, bulk_processing: {caller_joins: caller_joins}}))
    end
  end
end
