# [GENERAL] : Revisit this later
# Additional custom methods under core classes
# [Core class] ActiveRecord::Relation
#
module ActiveRecord
  class Relation
    
    # Can be used with only hash params
    # Since update_all will be attr=val operations, we can pass as hash.
    # Allowed options
    # [batch_size, exec_method_name, select]
    # The exec_method_name has to be either string or symbol of a public or whitelisted private instance method name in the class
    # using Ruby's public_method_defined?, public_send for public method evaluation/execution
    # using Ruby's private_method_defined? and our safe_send method for private method evaluation/execution
    # Please check UpdateAllBatchPerform::WHITELISTED_PRIVATE_METHODS for whitelisted private methods
    # Usages:
    # update_all_in_batches(updates_hash, nil, { batch_size: 100, exec_method_name: 'something' })
    # update_all_in_batches(updates_hash, nil, {batch_size: 100, exec_method_name: :something })
    # update_all_in_batches(updates_hash, nil, {batch_size: 100, exec_method_name: { 'method_1' => 'method_1_args','method_2' => 'method_2_args' })
    # In both the cases after doing an update_all with updates_hash for the first batch
    # a background job will be triggered to run the method options[:exec_method_name]
    # By default only the model table id will be selected.
    # if you want other columns to be selected please pass the same in options hash with :select as key
    # update_all_in_batches(updates_hash, nil, { batch_size: 100, exec_method_name: 'something', select: '*' })
    #
    def update_all_in_batches(updates_hash, conditions = nil, options = {})
      if options[:with_delay]
        options[:bulk_processing] = {}
        options[:bulk_processing][:caller_joins] = joins_values
        options[:exec_method_class] = options[:exec_method_class].to_s if options[:exec_method_class]
        return SidekiqWorker.enqueue(BulkProcessing::UpdateRecordsInBatches, set_queue: :update_records_in_batch, class_name: klass.name, updates_hash: updates_hash, conditions: conditions, options: options)
      end
      records_count      = 0

      stop_processing_flag = options.delete(:stop_processing_flag)
      throttling_options = options.delete(:throttling_options)

      batch_size         = options.delete(:batch_size).to_i
      batch_size         = (batch_size == 0 || batch_size >= 500) ? 500 : batch_size
      filter_conditions  = conditions
      class_of_relation  = (options[:exec_method_class] ? options[:exec_method_class] : self.klass)
      options            = options.slice(:exec_method_name,:exec_method_relation, :select, :args)
      args               = options[:args]
      select_columns     = options[:select] || "#{class_of_relation.table_name}.id"
      exec_methods       = options[:exec_method_name] ? fetch_exec_methods(options[:exec_method_name], class_of_relation, args) : nil
      exec_method_relation_exists = options[:exec_method_relation] && self.public_method_defined?(options[:exec_method_relation])

      throttling_limit = 0

      self.where(filter_conditions).select(select_columns).includes(options[:exec_method_relation]).find_in_batches(batch_size: batch_size) do |recs_batch|

        if stop_processing_flag.present? && BaseRedis.key_exists?(stop_processing_flag)
          next_id = recs_batch.first.try(:id)
          raise StandardError.new("batch processing stopped externally klass=#{model.name} next_id=#{next_id}")
        end

        if throttling_options.present? && throttling_limit >= (throttling_options[:limit] || batch_size)
          sleep(throttling_options[:sleep] || 0)
          throttling_limit = 0
        end

        record_ids = recs_batch.map(&:id)
        self.where(id: record_ids).update_all(updates_hash)
        if (exec_methods.present?)
          if exec_method_relation_exists
            record_ids = recs_batch.map{|rec| rec.send(options[:exec_method_relation]).try(:id)}
          end
          Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3!
          exec_methods.each_key do |exec_method_name|
            SidekiqWorker.enqueue(UpdateAllBatchPerform, klass_name: class_of_relation.name,
                                ids: record_ids, exec_method_name: exec_method_name, params: exec_methods[exec_method_name])
          end
        end
        records_count += recs_batch.length

        throttling_limit += recs_batch.length
      end
      records_count
    end

    def update_all_in_batches_async(updates_hash, conditions = nil, options = {})
      BulkProcessing::UpdateAllInBatchesAsync.new(self, updates_hash, conditions, options).execute
    end

    # Process records in batches and execute only the exec_method without any update_all operations
    def exec_method_in_batches_async(conditions = nil, options = {})
      BulkProcessing::ExecMethodInBatchesAsync.new(self, conditions, options).execute
    end

    private
    # Function returns as { 'method_1' => 'method_1_params','method_2' => 'method_2_params' }
    def fetch_exec_methods exec_method_name, class_of_relation, params = nil
      method_with_params = {}
      if exec_method_name.is_a?(Hash)
        exec_method_name.each_key do |method_name|
          method_with_params[method_name] = exec_method_name[method_name] if method_exists?(class_of_relation,method_name)
        end
      else
        method_with_params[exec_method_name] = params if method_exists?(class_of_relation,exec_method_name)
      end
      method_with_params
    end

    def method_exists?(class_of_relation, method_name)
      class_of_relation.public_method_defined?(method_name) || class_of_relation.private_method_defined?(method_name)
    end
  end

  class Base

    attr_accessor :event_uuid

    after_destroy :generate_event_id
    after_commit :generate_event_id, on: [:create, :update]

    def generate_event_id
      self.event_uuid = ::UUIDTools::UUID.timestamp_create.hexdigest
    end

    class << self
      def update_all_in_batches(*args)
        where(nil).update_all_in_batches(*args)
      end

      def update_all_in_batches_async(*args)
         where(nil).update_all_in_batches_async(*args)
      end

      def exec_method_in_batches_async(*args)
        where(nil).exec_method_in_batches_async(*args)
      end

      def concerned_with(*concerns)
        concerns.each do |concern|
          # require_dependency "#{name.underscore}/#{concern}"
        end
      end
    end
  end
end
