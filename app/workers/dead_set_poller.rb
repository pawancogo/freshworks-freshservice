# frozen_string_literal: true
class DeadSetPoller < BaseWorker
  sidekiq_options queue: :bg_dead_poller
  include Search::V2::Utils

  def perform(args)
    retry_sidekiq_dead_set
    retry_sqs_dead_set
  end

  private

  def retry_sidekiq_dead_set
    Sidekiq::DeadSet.new.each do |dead_job|
      dead_job.retry
    end
  end

  def retry_sqs_dead_set
    sqs_dead_set_client = SidekiqBlacklist.get_sqs_dead_set_client
    sqs_dead_set_client.bulk_poll do |message|
      begin
        process_job(message)
      rescue Exception => e
        Rails.logger.info "Exception in SQS Dead set poller, #{e.message}"
        NewRelic::Agent.notice_error(e, {})
      end
    end
  end

  def process_job(message)
    data = message['args'][0].to_h
    account_id = message['account_id']
    account_id = data['account_id'] if message['class'].eql?('SearchV2::SearchPoller')
    if account_id
      Sharding.select_shard_of(account_id) do
        Account.fetch_by_id(account_id).make_current
        if message['class'].eql?('SearchV2::SearchPoller')
          Search::V2::Utils.enqueue_v2_worker(message['args'][0].to_h)
        else
          enqueue_with_proper_class(message, data)
        end
      end
    else
      enqueue_with_proper_class(message, data)
    end
  end

  def enqueue_with_proper_class(message, data)
    SidekiqWorker::CLASS_MAPPING.key(message['enqueueing_class'] || 0).to_s.camelize.constantize.enqueue(Kernel.const_get(message['class']), data)
  end

  # To send out notification if dead set polling fails
  def self.sidekiq_retry_handler(msg, _exception)
    notify_on_retries_exhausted('Dead set poller retries exhausted', msg['args'].inspect)
    super
  end
end
