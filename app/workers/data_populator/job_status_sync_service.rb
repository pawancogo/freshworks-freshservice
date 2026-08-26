# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class JobStatusSyncService
      def initialize(args)
        @args = args.deep_symbolize_keys!
      end

      def push_to_central
        begin
          central_payload = CentralBlueprint.render_as_hash({}, options)
          central_payload[:skip_payload_building] = true
          Rails.logger.info("DataPopulator JobStatus uuid: #{Thread.current[:message_uuid]} payload: #{central_payload}")
          FreshpipeServices::PushToCentral.new(:central_v2).perform(central_payload)
        rescue => e
          Rails.logger.error("#{@args.log_string}, message=failed to send data populator status event to central, exception_message=#{e.message}}")
          NewRelic::Agent.notice_error(e, { args: @args.inspect, error_msg: e.message })
        end
      end

      private

      def options
        action_epoch_time = Time.now.utc
        {
          central_properties: central_properties,
          accept: true,
          payload_type: 'data_populator_status_sync',
          event_uuid: UUIDTools::UUID.timestamp_create.hexdigest, # Creates a new UUID using timestamp_create method and then converts it to a hexadecimal string representation using the hexdigest method, used to prevent duplicate events or to track events across different systems
          event_timestamp: action_epoch_time.iso8601(3),
          action_epoch: action_epoch_time.to_f,
          view: :v2
        }
      end

      def central_properties
        {
          populator_id: @args[:populator_id],
          data_model_name: @args[:data_model_name],
          func_name: @args[:func_name],
          status: @args[:status],
          error: @args[:error]
        }
      end
    end
  end
end
