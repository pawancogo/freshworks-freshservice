# frozen_string_literal: true

module Central::Sync::Models
  class ApplicationStaticProperty < Base
    APPLICATION_STATUS = Cmdb::Application::STATUS_CODES.map { |status_code, name| [status_code, { name:  name.to_s.titleize}] }.to_h
    APPLICATION_TYPE = Cmdb::Application::APP_TYPES.map { |id, type| [id, { name: type.to_s.titleize}] }.to_h
    PAYLOAD_TYPE = 'application_static_dependency_create'

    def initialize(args)
      @job_id = args[:job_id]
      @model = args[:model]
      @meta = args[:meta]
    end

    private

    def process_records(max_batch_limit)
      status = Central::SyncStatus.fetch(job_id)
      (1..6).each do |index|
        next if APPLICATION_STATUS[index].nil? && APPLICATION_TYPE[index].nil?
        payload = CentralBlueprint.render_as_hash(nil, blueprint_options(index))
        payload[:skip_payload_building] = true
        LoadBalancedSidekiqWorker.enqueue(FreshPipe, { params: payload, version: 2 })
        status&.update_progress(last_model_id: index, records_processed: index)
      end
      status&.complete
    end

    def total_records(max_batch_limit)
      (APPLICATION_STATUS.size + APPLICATION_TYPE.size)
    end

    def central_properties(id)
      properties = {id: id}
      properties[:software_status] = APPLICATION_STATUS[id] if APPLICATION_STATUS[id]
      properties[:software_type] = APPLICATION_TYPE[id] if APPLICATION_TYPE[id]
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
