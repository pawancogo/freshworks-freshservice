# frozen_string_literal: true

module Central::Sync::Models
  class ContractStaticProperty < Base
    STATUS = { 1 => {name:'Draft'}, 2 => {name:'Pending Approval'}, 3 => {name:'Approved'}, 4 => {name:'Active'}, 5 => {name:'Expired'}, 6 => {name:'Rejected'}, 7 => {name:'Terminated'}, 8 => {name:'Pending Signature'}, 9 => {name:'Signed'}, 10 => {name:'Declined to sign'} }
    LICENSE_TYPE = { 3 => {name:'Volume'}, 4 => {name:'Enterprise'}, 6 => {name:'Trial'}, 1 => {name:'Open Source'}, 5 => {name: 'Free'}, 2 => {name:'Commercial'} }
    BILLING_CYCLE = { 1 => {name: 'Monthly'}, 3 => {name: 'Quarterly'}, 6 => {name: 'Half Yearly'}, 12 => {name: 'Annual'}, 0 => {name: 'One Time'} }
    PAYLOAD_TYPE = 'contract_static_dependency_create'

    def initialize(args)
      @job_id = args[:job_id]
      @model = args[:model]
      @meta = args[:meta]
    end

    private

    def process_records(max_batch_limit)
      status = Central::SyncStatus.fetch(job_id)
      (0..12).each do |index|
        next if STATUS[index].nil? && LICENSE_TYPE[index].nil? && BILLING_CYCLE[index].nil?
        payload = CentralBlueprint.render_as_hash(nil, blueprint_options(index))
        payload[:skip_payload_building] = true
        LoadBalancedSidekiqWorker.enqueue(FreshPipe, { params: payload, version: 2 })
        status&.update_progress(last_model_id: index, records_processed: index)
      end
      status&.complete
    end

    def total_records(max_batch_limit)
      # the total records as of now is 12 and less than max_batch_limit
      # if the records in this model exceed max_batch_limit in future, need to increase the max_batch_limit
      (STATUS.size + LICENSE_TYPE.size + BILLING_CYCLE.size)
    end

    def central_properties(id)
      # NOTE: In future if we create separate tables in Freshservice for these properties, make sure to differentiate between the id and entity_id while pushing central data (refer: contract_type central push)
      properties = {id: id}
      properties[:status] = STATUS[id] if STATUS[id]
      properties[:license_type] = LICENSE_TYPE[id] if LICENSE_TYPE[id]
      properties[:billing_cycle] = BILLING_CYCLE[id] if BILLING_CYCLE[id]
      properties
    end

    def blueprint_options(id)
      action_epoch_time = Time.now.utc
      {
        payload_type: PAYLOAD_TYPE,
        event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
        accept: true,
        view: :v2,
        central_operation: 'create',
        action_epoch: action_epoch_time.to_f,
        event_timestamp: action_epoch_time.iso8601(3),
        central_properties: central_properties(id)
      }
    end
  end
end
