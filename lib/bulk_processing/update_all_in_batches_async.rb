# frozen_string_literal: true
module BulkProcessing
  class UpdateAllInBatchesAsync
    MAXIMUM_INLINE_RECORDS_COUNT = 5000

    attr_reader :current_class, :updates_hash, :conditions, :options, :records_count, :maximum_inline_records_count, :caller_joins

    def initialize(current_class, updates_hash, conditions, options = {})
      @updates_hash = updates_hash
      @conditions = conditions
      @caller_joins = options.dig(:bulk_processing, :caller_joins)&.map(&:to_sym)
      @current_class = current_class.joins(caller_joins)
      @options = BulkProcessing::Util.get_whitelisted_options(options)
      @records_count = 0
      @maximum_inline_records_count = MAXIMUM_INLINE_RECORDS_COUNT
    end

    def execute
      while (recs_batch = fetch_records_in_batch).present? do
        record_ids, next_batch_id = calculate_record_ids_and_batch_size(recs_batch)
        update_records(record_ids)
        push_to_downstream(recs_batch, record_ids)
        add_to_records_count(record_ids.size)
        next if below_inline_records_capacity?
        enqueue_next_batch_processing(next_batch_id) if next_batch_id
        break
      end
      records_count
    end

    private

    def batch_size
      @batch_size ||= BulkProcessing::Util.find_batch_size(options[:batch_size])
    end

    def class_of_relation
      @class_of_relation ||= BulkProcessing::Util.find_class_of_relation(options[:exec_method_class], current_class.klass)
    end

    def select_columns
      @select_columns ||= BulkProcessing::Util.construct_select_columns(options[:select], "#{class_of_relation.table_name}.id")
    end

    def exec_methods
      @exec_methods ||= BulkProcessing::Util.construct_exec_methods(options[:exec_method_name], class_of_relation, options[:args])
    end

    def start_id
      options[:start_id] || 0
    end

    def fetch_records_in_batch
      current_class.where(conditions).where("#{current_class.table_name}.id >= ?", start_id).select(select_columns).includes(options[:exec_method_relation]).limit(batch_size + 1)
    end

    def below_inline_records_capacity?
      maximum_inline_records_count > records_count
    end

    def available_inline_record_capacity
      maximum_inline_records_count - records_count
    end

    def enqueue_next_batch_processing(next_batch_id)
      Rails.logger.info "Inside update all in batches sync: #{current_class.klass.name.to_s} start_id: #{next_batch_id}"
      SidekiqWorker.enqueue(BulkProcessing::UpdateRecordsInBatches, class_name: current_class.klass.name.to_s, updates_hash: updates_hash, conditions: conditions, options: options.merge(
        {start_id: next_batch_id, bulk_processing: {caller_joins: caller_joins}}))
    end

    def update_records(record_ids)
      current_class.where(id: record_ids).update_all(updates_hash)
    end

    def populate_record_ids_based_on_exec_method_relation(recs_batch, record_ids)
      if BulkProcessing::Util.exec_method_relation_exists?(options[:exec_method_relation], current_class)
        recs_batch.map { |rec| rec.send(options[:exec_method_relation]).try(:id) }
      else
        record_ids
      end
    end

    def push_to_downstream(recs_batch, record_ids)
      return if exec_methods.blank?
      exec_record_ids = populate_record_ids_based_on_exec_method_relation(recs_batch, record_ids)
      exec_methods.each_key do |exec_method_name|
           SidekiqWorker.enqueue(UpdateAllBatchPerform, klass_name: class_of_relation.name,
                                         ids: exec_record_ids, exec_method_name: exec_method_name, params: exec_methods[exec_method_name])
         end
    end

    def add_to_records_count(count)
      @records_count += count
    end

    def calculate_record_ids_and_batch_size(recs_batch)
      record_ids = recs_batch.ids
      next_batch_id = record_ids[batch_size]
      record_ids = record_ids[0, batch_size]
      if available_inline_record_capacity < record_ids.size
        next_batch_id = record_ids[available_inline_record_capacity]
        record_ids = record_ids[0, available_inline_record_capacity]
      end
      [record_ids, next_batch_id]
    end
  end
end
