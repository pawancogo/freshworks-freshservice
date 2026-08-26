# frozen_string_literal: true

module IntegrationServices
  module Services
    module Freddy
      class ContextSwitch
        def initialize(params:)
          @params = params.with_indifferent_access
        end

        def call
          Rails.logger.info("FREDDY_CONTEXT_SWITCH_PAYLOAD uuid: #{Thread.current[:message_uuid]} payload: #{central_payload}")
          FreshpipeServices::PushToCentral.new(:central_v2).perform(central_payload)
        end

        private

        def central_payload
          payload = CentralBlueprint.render_as_hash({}, central_blueprint_options)
          payload[:skip_payload_building] = true
          payload
        end

        def central_blueprint_options
          action_epoch_time = Time.now.utc
          {
            central_properties: payload,
            accept: true,
            payload_type: 'va_scope_switch',
            event_uuid: UUIDTools::UUID.timestamp_create.hexdigest,
            event_timestamp: action_epoch_time.iso8601(3),
            action_epoch: action_epoch_time.to_f,
            view: :v2
          }
        end

        def payload
          {
            conversation_id: @params.dig(:conversation_id) || @params.dig(:channel_context, :conversation_id),
            channel_product: @params.dig(:channel_context, :channel_type),
            user_id: @params.dig(:channel_context, :user_id), # to be deleted
            external_id: @params.dig(:channel_context, :group_id),  # to be deleted
            external_thread_id: @params.dig(:channel_context, :channel_message_id) || @params.dig(:channel_context, :channel_thread_id), # to be deleted
            thread_id: @params.dig(:channel_context, :dm_thread_id),
            group_id: @params.dig(:channel_context, :group_id)
          }
        end
      end
    end
  end
end
