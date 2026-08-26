# frozen_string_literal: true
class BgBlacklistPoller < BaseWorker
  sidekiq_options queue: :bg_blacklist_poller

  # rubocop:disable Metrics/PerceivedComplexity, Metrics/AbcSize, Metrics/CyclomaticComplexity
  def perform(args)
    pr_sqs_client = SidekiqBlacklist.get_primary_client
    sr_sqs_client = SidekiqBlacklist.get_secondary_client
    is_delete = args[:skip_processing].to_bool rescue false

    pr_sqs_client.bulk_poll do |message|
    
      if(message['account_id'].to_i.eql?(Account.current.id) && (args[:queue].eql?('*') || args[:queue].include?(message['queue']) || args[:queue].include?(message['ori_que'])))
        next if is_delete # No processing is needed if skip_processing is set, poller automatically deletes the messages from queue after polling.
        SidekiqWorker.enqueue(Kernel.const_get(message['class']), message['args'][0].to_h)
      else
        sr_sqs_client.send_message(message_body: message)
      end
    end
  end
  # rubocop:enable Metrics/PerceivedComplexity, Metrics/AbcSize, Metrics/CyclomaticComplexity
end
