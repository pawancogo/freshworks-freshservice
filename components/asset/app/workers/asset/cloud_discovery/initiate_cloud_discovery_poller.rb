# frozen_string_literal: true
class Asset::CloudDiscovery::InitiateCloudDiscoveryPoller < BaseWorker
  sidekiq_options queue: :cloud_discovery_data_poller
  include Asset::CloudPoller

  def perform(args)
    queue_attribs = queue_attributes
    no_of_msgs = queue_attribs['ApproximateNumberOfMessages'].to_i
    no_of_pollers_running = pollers_count
    required = no_of_msgs / MSGS_PER_POLLER
    required_no_of_pollers = (required > MAX_NUM_OF_POLLERS) ? MAX_NUM_OF_POLLERS : required.ceil
    new_no_of_pollers = required_no_of_pollers - no_of_pollers_running
    Rails.logger.info("initiate_cloud_discovery_poller | Cloud poller stats: {no_of_msgs: #{no_of_msgs}, no_of_pollers_running: #{no_of_pollers_running}, required_no_of_pollers: #{required_no_of_pollers}} ")
    new_no_of_pollers.times do
      GlobalSidekiqWorker.enqueue(Asset::CloudDiscovery::CloudDiscoveryDataPoller, {})
    end
  end
end
