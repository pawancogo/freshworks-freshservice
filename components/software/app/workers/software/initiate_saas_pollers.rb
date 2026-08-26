# frozen_string_literal: true
class Software::InitiateSaasPollers < BaseWorker
  sidekiq_options queue: :saas_data_poller

  include Software::SaasPoller

  def perform(args)
    no_of_msgs = queue_attributes['ApproximateNumberOfMessages'].to_i
    no_of_pollers_running = pollers_count
    required_no_of_pollers = ((required = no_of_msgs / MSGS_PER_POLLER) > MAX_NUM_OF_POLLERS) ? MAX_NUM_OF_POLLERS : required.ceil
    new_no_of_pollers = required_no_of_pollers - no_of_pollers_running
    Rails.logger.info("SaaS Poller: Stats: {no_of_msgs: #{no_of_msgs}, no_of_pollers_running: #{no_of_pollers_running}, required_no_of_pollers: #{required_no_of_pollers}} ")
    new_no_of_pollers.times do
      GlobalSidekiqWorker.enqueue(Software::SaasDataPoller, {})
    end
  end
end
