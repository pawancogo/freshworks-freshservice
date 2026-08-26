# frozen_string_literal: true

module Central::Sync::Models
  class PurchaseOrderStaticProperty < Base
    STATUS = Pom::PurchaseOrder.status_ids.each_with_object({}) { |(k, v), r| r[v] = k.humanize }
    PAYLOAD_TYPE = 'purchase_order_static_dependency_create'

    def initialize(args)
      @job_id = args[:job_id]
      @model = args[:model]
      @meta = args[:meta]
    end

    private

    def process_statuses
      status = Central::SyncStatus.fetch(job_id)
      index = 0
      STATUS.each do |key, _value|
        payload = CentralBlueprint.render_as_hash(nil, blueprint_options(key))
        payload[:skip_payload_building] = true
        LoadBalancedSidekiqWorker.enqueue(FreshPipe, { params: payload, version: 2 })
        status&.update_progress(last_model_id: key, records_processed: index += 1 )
      end
      status&.complete
    end

    def process_records(max_batch_limit)
      process_statuses
    end

    def total_records(max_batch_limit)
      # the total records as of now is 9 and less than max_batch_limit
      # if the records in this model exceed max_batch_limit in future, need to increase the max_batch_limit
      STATUS.count
    end

    def central_properties(id)
      {id: id, status: {name: STATUS[id]}}
    end

    def blueprint_options(id)
      action_epoch_time = Time.now.utc
      {
        payload_type: PAYLOAD_TYPE,
        event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
        action_epoch: action_epoch_time.to_f,
        event_timestamp: action_epoch_time.iso8601(3),
        accept: true,
        view: :v2,
        central_properties: central_properties(id)
      }
    end
  end
end
