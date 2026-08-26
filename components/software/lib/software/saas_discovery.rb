# frozen_string_literal: true
module Software::SaasDiscovery
  class Properties
    attr_accessor :correlation_id, :instance_identifier, :payload, :entity_type, :config_id, :config_name, :transaction_id, :payload_id, :trace_id, :application_id, :application_name, :success_count, :failure_count, :total_count, :errors_hash, :is_hagrid_enabled

    def initialize(args)
      User.current = Account.current.system_user_from_cache
      @correlation_id = args[:correlation_id]
      @payload = fetch_payload(args)
      @instance_identifier = @payload[:instance_identifier]
      set_entity_type(args[:payload_type])
      @config_id = @payload[:config_id]
      @config_name = @payload[:config_name]
      @transaction_id = args[:transaction_id]
      @payload_id = args[:payload_id] || @correlation_id
      @trace_id = args[:trace_id]
      @is_hagrid_enabled = args[:is_hagrid_enabled]
      @application_id = @payload[:application_id]
      @success_count = @failure_count = @total_count = 0
      @errors_hash = []
    end

    private

    def set_entity_type(payload_type)
      @entity_type = payload_type
      @entity_type = 'application_user_usage' if @entity_type == 'application_user' && @payload[:application_users].detect { |app_user| app_user.try(:[], :usage_data).present? }
    end

    def fetch_payload(args)
      s3_path = "#{@correlation_id}_#{args[:payload_type]}_#{Account.current.id}"
      JSON.parse(CloudAdapter::Storage.read(s3_path, S3_CONFIG[:temp_bucket])).deep_symbolize_keys!
    end
  end

  class SyncStatus
    def self.push_sync_status(properties)
      return if properties.success_count == 0 && properties.failure_count == 0
      action_epoch_time = Time.now.utc
      actor = Enrichment::Actor.new()
      options = {
          central_properties: central_properties(properties),
          accept: true,
          payload_type: 'saas_sync_status',
          event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
          event_timestamp: action_epoch_time.iso8601(3),
          action_epoch: action_epoch_time.to_f,
          actor_payload: { id: actor.id, name: actor.name, type: actor.type },
          event_info: { ip_address: nil, message_uuid: nil },
          view: :v2
        }
      central_payload = CentralBlueprint.render_as_hash({}, options)
      central_payload[:skip_payload_building] = true
      FreshpipeServices::PushToCentral.new(:central_v2).perform(central_payload)
    end

    private

    def self.central_properties(properties)
      {transaction_id: properties.transaction_id, correlation_id: properties.correlation_id, config_id: properties.config_id, instance_identifier: properties.instance_identifier, application_id: properties.application_id, application_name: properties.application_name, success_count: properties.success_count, failure_count: properties.failure_count, total_count: properties.total_count, errors_hash: properties.errors_hash, account_id: Account.current.id, entity_type: properties.entity_type, payload_id: properties.payload_id, trace_id: properties.trace_id, is_hagrid_enabled: properties.is_hagrid_enabled}
    end
  end
end
