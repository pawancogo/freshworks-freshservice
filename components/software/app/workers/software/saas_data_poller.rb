# frozen_string_literal: true
class Software::SaasDataPoller < BaseWorker
  sidekiq_options queue: :saas_data_poller

  include Software::SaasPoller

  # rubocop:disable Metrics/AbcSize
  def perform(args)
    # To-Do : Logging levels can be changed to DEBUG once the pollers & processors became stable. Current logging levels (INFO & ERROR) help us to monitor.
    begin
      poller_id = jid
      register_poller(poller_id)

      saas_queue = CloudAdapter::Sqs.new(queue_name: SQS[:saas_discovery_queue])
      saas_queue.before_poll do |stats|
        throw :stop_polling if stats.received_message_count >= Software::SaasPoller::MSGS_PER_POLLER
      end

      poller_stats = saas_queue.bulk_poll(message_attribute_names: META_ATTRIBUTES_LIST) do |mesg, mesg_attributes|
        begin
          account_id = mesg_attributes['AccountID'].string_value
          payload_type = mesg_attributes['PayloadType'].string_value
          correlation_id = mesg_attributes['CorrelationId'].string_value
          transaction_id = mesg_attributes['TransactionId']&.string_value
          payload_id = mesg_attributes['PayloadId']&.string_value
          trace_id = mesg_attributes['TraceId']&.string_value
          is_hagrid_enabled = mesg_attributes['IsHagridEnabled']&.string_value
          Rails.logger.info("SaaS Poller: Poller# #{poller_id} is processing #{mesg.inspect}") # To-Do : Remove after testing
          if payload_type == 'application_user_delete'
            Rails.logger.info('skipping the application_user_delete payload')
          else
            # To-Do : Explore options to use 'LoadBalancedSidekiqWorker', currently Account.current presence is assumed but won't work here
            SidekiqWorker.enqueue((payload_type == 'application') ? Software::SaasAppDataProcessor : Software::SaasAppUserDataProcessor, { account_id: account_id, payload: mesg, payload_type: payload_type, correlation_id: correlation_id, transaction_id: transaction_id, payload_id: payload_id, trace_id: trace_id, is_hagrid_enabled: is_hagrid_enabled })
          end
        rescue => processing_excep # Rescued here to log and remove the unprocessable message from SQS queue. Throwing from this block will keep the message in the queue as is.
          Rails.logger.error("SaaS Poller: Error: Failed while processing message - #{processing_excep.message} at #{processing_excep.backtrace.first}")
        end
      end
      stats = {request_count: poller_stats.request_count, received_message_count: poller_stats.received_message_count, last_message_received_at: poller_stats.last_message_received_at, polling_started_at: poller_stats.polling_started_at, polling_stopped_at: poller_stats.polling_stopped_at }
      FsLogger.discovery("id:#{poller_id}, ver:0, acc:0, type:SaaS, os_type:0, error_code:0, data:#{stats.to_json}") # Writing to discovery.log for observation through Baikal
    rescue => e
      Rails.logger.error("SaaS Poller: Error: Failed while polling queue - #{e.message} at #{e.backtrace.first}")
    ensure
      deregister_poller(poller_id)
    end
  end
  # rubocop:enable Metrics/AbcSize
end
