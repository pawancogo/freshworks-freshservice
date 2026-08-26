# frozen_string_literal: true
module Users
  module CloudSync
    class SyncStatus
      def self.push_sync_status(properties)
        begin
          action_epoch_time = Time.now.utc
          actor = Enrichment::Actor.new()
          options = {
            central_properties: central_properties(properties),
            accept: true,
            payload_type: 'app_ecosystem_asset_cloud_sync_status',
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
          log.error("#{properties.log_string}, message=failed to send cloud sync status event to central, exception_message=#{e.message}, exception_backtrace=#{e.backtrace.take(10)}")
          NewRelic::Agent.notice_error(e, { args: properties.inspect, error_msg: e.message })
        end
      end

      private

      def self.central_properties(metadata)
        { transaction_id: metadata[:transaction_id], config_id: metadata[:config_id], app_id: metadata[:app_id], success_count: metadata[:success_count], failure_count: metadata[:failure_count], total_count: metadata[:total_count], failed_users: metadata[:failed_users], errors: [], account_id: metadata[:account_id], entity_provider: metadata[:sub_category], entity_type: metadata[:payload_type], payload_id:metadata[:payload_id], trace_id: metadata[:trace_id], tenant_id: metadata[:tenant_id], page_index: metadata[:page_index], job_id: metadata[:job_id], fs_domain: metadata[:fs_domain], action: 'UPSERT', provider_ref_id: metadata[:provider_ref_id], is_sync_status_enabled: metadata[:is_sync_status_enabled], is_hagrid_payload: metadata[:is_hagrid_payload] }
      end
    end
  end
end
