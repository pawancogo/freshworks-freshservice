# frozen_string_literal: true
class Asset::CloudDiscovery::CloudDiscoveryDataPoller < BaseWorker
  sidekiq_options queue: :cloud_discovery_data_poller
  include Asset::CloudPoller
  include Asset::CloudDiscovery::CloudDiscoveryUtilities

  def perform(args)
    begin
      register_poller(jid)
      cloud_queue = CloudAdapter::Sqs.new(queue_name: SQS[:cloud_discovery_queue])
      poller_result = cloud_queue.bulk_poll(message_attribute_names: META_ATTRIBUTES_LIST) do |_message, message_attributes|
        begin
          message = read_s3_payload(message_attributes['S3_FILE_PATH'][:string_value])
          process_action(message)
        rescue => processing_excep
          Rails.logger.error("class=cloud_discovery_data_poller, method=perform, sqs_message_attributes=#{message_attributes}, message=Failed while processing SQS message, exception_message=#{processing_excep.message}, exception_backtrace=#{processing_excep.backtrace.take(20)}")
        end
      end
      write_poller_stats(poller_result)
    rescue => e
      Rails.logger.error("class=cloud_discovery_data_poller, method=perform, error_message=Failed while polling queue, exception_message=#{e.message}, exception_backtrace=#{e.backtrace.take(20)}")
    ensure
      deregister_poller(jid)
    end
  end

  def process_action(message)
    account_id = message[:metadata][:account_id]
    Rails.logger.info("class=cloud_discovery_data_poller, method=process_action, trace_id=#{message.dig(:metadata, :trace_id)}, account_id=#{account_id}, action=#{message[:metadata][:action]}, payload_type=#{message[:metadata][:payload_type]}, sub_category=#{message[:metadata][:sub_category]}, payload_id=#{message.dig(:metadata, :payload_id)}")
    case message[:metadata][:action]
    when *ACTION_NAMES
      SidekiqWorker.enqueue(Asset::CloudDiscovery::AssetsDataProcessor, { account_id: account_id, msg: message })
    when DELETE_ASSET
      SidekiqWorker.enqueue(Asset::CloudDiscovery::AssetsDataProcessor, { account_id: account_id, msg: message })
    when CREATE_RELATION
      if message[:metadata][:is_sync_status_enabled]
        SidekiqWorker.enqueue(Asset::CloudDiscovery::RelationsDataProcessor, { account_id: account_id, msg: message })
      else
        SidekiqWorker.enqueue_in(10.minutes, Asset::CloudDiscovery::RelationsDataProcessor, { account_id: account_id, msg: message })
      end
    when CLEANUP_ASSET
      SidekiqWorker.enqueue(Asset::CloudDiscovery::CloudAssetCleanup, { account_id: account_id, msg: message })
    else
      Rails.logger.error("class=cloud_discovery_data_poller, method=process_action, trace_id=#{message.dig(:metadata, :trace_id)}, account_id=#{account_id}, payload_id=#{message.dig(:metadata, :payload_id)}, message=No matching action for cloud discovery data")
    end
  end

  def write_poller_stats(poller_result)
    poller_stats = { request_count: poller_result.request_count, received_message_count: poller_result.received_message_count, last_message_received_at: poller_result.last_message_received_at, polling_started_at: poller_result.polling_started_at, polling_stopped_at: poller_result.polling_stopped_at }
    FsLogger.discovery("id:#{jid}, ver:0, acc:0, type:Cloud, os_type:0, error_code:0, data:#{poller_stats.to_json}")
  end
end
