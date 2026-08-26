# frozen_string_literal: true
module Asset
  module CloudDiscovery
    class Message
      attr_reader :metadata, :payload
      attr_accessor :log_string, :properties

      def initialize(message)
        message.deep_symbolize_keys!
        @metadata = Metadata.new(message[:msg][:metadata])
        @payload = Payload.new(message[:msg][:payload])
        @log_string = "transaction_id=#{@metadata.transaction_id}, account_id=#{Account.current.id}, trace_id=#{@metadata.trace_id}, action=#{@metadata.action}, payload_type=#{@metadata.payload_type}, subcategory=#{@metadata.sub_category}, payload_id=#{@metadata.payload_id}, is_sync_status_enabled=#{@metadata.is_sync_status_enabled}"
        @properties = Asset::CloudDiscovery::Properties.new(@metadata) # This obj will hold the entity count data
        @properties.total_count = @payload.data_count # Write the total assets count in current payload
        @properties.log_string += ", total_count=#{@payload.data_count}"
      end

      def dig(*keys)
        result = self
        keys.each do |key|
          result = result[key] if result.is_a?(Hash)
          break if result.nil?
        end
        result
      end
    end

    class Metadata
      include ActiveModel::Validations
      include Asset::CloudDiscovery::CloudDiscoveryUtilities

      attr_reader :origin, :category, :sub_category, :action, :started_at, :trace_id, :transaction_id, :account_id, :payload_type, :job_id, :page_index, :config_id, :app_id, :payload_id, :asset_type, :fs_domain, :tenant_id, :provider_ref_id, :is_sync_status_enabled, :is_hagrid_payload

      def initialize(metadata)
        @origin = metadata[:origin]
        @category = metadata[:category]
        @sub_category = metadata[:sub_category]
        @action = metadata[:action]
        @started_at = metadata[:started_at]
        @trace_id = metadata[:trace_id]
        @transaction_id = metadata[:transaction_id]
        @account_id = metadata[:account_id]
        @payload_type = metadata[:payload_type]
        @job_id = metadata[:job_id]
        @page_index = metadata[:page_index]
        @fs_domain = metadata[:fs_domain]
        @tenant_id = metadata[:tenant_id]
        @config_id = metadata[:config_id] # Added during cloud sync status
        @app_id = metadata[:app_id] # Added during cloud sync status
        @payload_id = metadata[:payload_id] # Added during cloud sync status
        @provider_ref_id = metadata[:provider_ref_id] # Contains azure subscriptionID or AWS account ID
        @is_sync_status_enabled = metadata[:is_sync_status_enabled] # Check if integration is enabled with sync status feature
        @is_hagrid_payload = metadata[:is_hagrid_payload] # Check if payload is from hagrid , Used by asset cleanup
        @asset_type = get_category_mapping["#{@sub_category}_#{@payload_type}".to_sym]
      end
    end

    class Payload
      include ActiveModel::Model
      attr_reader :data_count, :data

      def initialize(payload)
        @data_count = payload.count
        @data = payload
      end
    end

    # Sync status section begins here
    class Properties
      attr_accessor :success_count, :failure_count, :total_count, :errors, :log_string, :entity_type, :entity_provider
      attr_reader :entity_type, :metadata

      def initialize(metadata)
        @total_count = @success_count = @failure_count = 0
        # Sample values: AZURE_VIRTUAL_MACHINE in case of assets listing payload, AZURE_SG_VM in case of relations payload
        @entity_type = metadata.payload_type
        @entity_provider = metadata.sub_category
        @metadata = metadata
        @log_string = "transaction_id=#{metadata.transaction_id}, account_id=#{Account.current.id}, trace_id=#{metadata.trace_id}, action=#{metadata.action}, payload_type=#{metadata.payload_type}, subcategory=#{metadata.sub_category}, payload_id=#{metadata.payload_id}, is_sync_status_enabled=#{metadata.is_sync_status_enabled}"
        @errors = []
        validate_metadata(metadata)
      end

      def validate_metadata(metadata)
        %i[action trace_id sub_category payload_type page_index].each do |property|
          value = metadata.send(property)
          @errors << { field: property, message: "#{property} is absent", code: 'required_property_absent' } if value.blank?
        end
      end

      def add_total_count(total_count)
        @log_string += ", total_count=#{total_count}"
      end
    end

    class SyncStatus
      def self.push_sync_status(properties)
        begin
          action_epoch_time = Time.now.utc
          actor = Enrichment::Actor.new()
          options = {
            central_properties: central_properties(properties),
            accept: true,
            payload_type: 'cloud_sync_status',
            event_uuid: UUIDTools::UUID.timestamp_create.hexdigest, # Creates a new UUID using timestamp_create method and then converts it to a hexadecimal string representation using the hexdigest method, used to prevent duplicate events or to track events across different systems
            event_timestamp: action_epoch_time.iso8601(3),
            action_epoch: action_epoch_time.to_f,
            actor_payload: { id: actor.id, name: actor.name, type: actor.type },
            event_info: { ip_address: nil, message_uuid: nil },
            view: :v2
          }
          central_payload = CentralBlueprint.render_as_hash({}, options)
          central_payload[:skip_payload_building] = true
          # TODO: Remove this log
          Rails.logger.info("message=logging central payload, payload=#{central_payload}")
          FreshpipeServices::PushToCentral.new(:central_v2).perform(central_payload)
        rescue => e
          Rails.logger.error("#{properties.log_string}, message=failed to send cloud sync status event to central, exception_message=#{e.message}, exception_backtrace=#{e.backtrace.take(10)}")
          NewRelic::Agent.notice_error(e, { args: properties.inspect, error_msg: e.message })
        end
      end

      private

      def self.central_properties(properties)
        metadata = properties.metadata
        { transaction_id: metadata.transaction_id, config_id: metadata.config_id, app_id: metadata.app_id, success_count: properties.success_count, failure_count: properties.failure_count, total_count: properties.total_count, errors: properties.errors, account_id: metadata.account_id, entity_provider: properties.entity_provider, entity_type: properties.entity_type, payload_id: metadata.payload_id, trace_id: metadata.trace_id, tenant_id: metadata.tenant_id, page_index: metadata.page_index, job_id: metadata.job_id, fs_domain: metadata.fs_domain, action: metadata.action, provider_ref_id: metadata.provider_ref_id, is_sync_status_enabled: metadata.is_sync_status_enabled, is_hagrid_payload: metadata.is_hagrid_payload }
      end
    end
  end
end
