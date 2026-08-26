# frozen_string_literal: true
module SearchV2
  class BulkSearchIndex < BaseWorker
    sidekiq_options queue: :es_bulk_index, retry: 2

    BATCH_SIZE = 500

    # index types (index_type): association_es, custom_query
    def perform(args)
      begin
        Current::MigrationQueue.enable_migration_queue!
        jid_redis_key = job_redis_key(args.deep_symbolize_keys!) # Used to stop the job when a new job with same args is running
        doc_redis_key = document_redis_key(args.deep_symbolize_keys!) # Used to start reindexing from the last batch when job is restarted
        set_jid_redis(args, jid_redis_key, doc_redis_key)
        start_id = $redis_others.get(doc_redis_key).to_i
        Sharding.run_on_replica do
          if args[:split_class].present?
            custom_split_query(args, doc_redis_key, jid_redis_key, start_id)
          else
            custom_query(args, doc_redis_key, jid_redis_key, start_id)
          end
        end
        $redis_others.del(doc_redis_key)
        $redis_others.del(jid_redis_key)
      rescue Exception => e
        Rails.logger.info "Bulk Search Index exception encountered for account_id #{args[:account_id]} and the Args are : #{args.inspect}, message: #{e.message}"
        NewRelic::Agent.notice_error(e, { arguments: args })
        raise e
      end
    end

    private

    def set_jid_redis(args, jid_redis_key, doc_redis_key)
      $redis_others.del(doc_redis_key) if !jid.eql?($redis_others.get(jid_redis_key))
      $redis_others.set(jid_redis_key, jid)
    end

    def custom_query(args, doc_redis_key, jid_redis_key, start_id)
      args[:joins] = symbolize_joins(args[:joins])
      objects = Account.current.send(args[:module_type]).where(args[:conditions]).joins(args[:joins])
      objects = objects.use_index(args[:use_index]) if args[:use_index].present?

      process_in_batches(objects, doc_redis_key, jid_redis_key, start_id) do |item|
        # For a standard query, the item itself is the object to be indexed.
        item
      end
    end

    def custom_split_query(args, doc_redis_key, jid_redis_key, start_id)
      args[:split_joins] = symbolize_joins(args[:split_joins])
      objects = args[:split_class].constantize.select(:id, args[:object_id_column]).where(args[:conditions]).joins(args[:split_joins]).preload(args[:split_joins])
      objects = objects.use_index(args[:use_index]) if args[:use_index].present? # To force index. Eg. 'helpdesk_ticket_additional_data FORCE INDEX(primary)'

      process_in_batches(objects, doc_redis_key, jid_redis_key, start_id) do |item|
        # For a split query, the object to be indexed is the preloaded association.
        item.send(args[:split_joins])
      end
    end

    def process_in_batches(objects, doc_redis_key, jid_redis_key, start_id)
      effective_start_id = start_id.eql?(0) ? nil : start_id
      current_entity_id = effective_start_id

      objects.find_in_batches(batch_size: BATCH_SIZE, start: effective_start_id) do |batch|
        return if should_stop_job?(jid_redis_key) # Stop if a new job is running

        batch.each do |item|
          indexable_object = yield(item) # Get the final object via the block
          next unless indexable_object

          send_to_search_service(indexable_object)
          current_entity_id = indexable_object.id
        end

        # Set redis with the ID of the last processed object in the batch
        $redis_others.set(doc_redis_key, current_entity_id)
      end
    end

    def should_stop_job?(jid_redis_key)
      !jid.eql?($redis_others.get(jid_redis_key))
    end

    def symbolize_joins(joins)
      (joins.is_a?(String) && !joins.include?('JOIN')) ? joins.to_sym : joins
    end

    # Eg. "SEARCH_tickets_ID:priority:1:5678"
    def document_redis_key(args, account_id = Account.current.id)
      "SEARCH_#{args[:module_type]}_ID:#{args[:attribute]}:#{args[:value]}:#{account_id}"
    end

    def job_redis_key(args, account_id = Account.current.id)
      "SEARCH_JOB_#{args[:module_type]}_ID:#{args[:attribute]}:#{args[:value]}:#{account_id}"
    end

    def send_to_search_service(item, account_id = Account.current.id)
      begin
        item.send(:push_to_central_v2, item.collect_properties_v2({ payload_type: "#{item.central_v2_target}_sync_search" }))
      rescue => e
        Rails.logger.info "Reindexing for account_id #{account_id} and model #{item.class} and id #{item.id} and #{e.message}"
      end
    end
  end
end
