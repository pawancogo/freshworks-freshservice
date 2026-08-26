# frozen_string_literal: true
class ContractFeature < Features::Feature
	include FeatureDependents
	include Reports::Freshvisuals::ConfigPublisher

  after_create :push_to_central

  def trigger_post_signup_callbacks
    push_to_central
  end

  private

  def push_to_central
    # push create event to central for all constant data
    # destroy is not handled as we need to have a common approach to delete data in central on feature drop; Also these are constant data needs to be present for all accounts
    sync_params = { account_id: Account.current.id, model: :contract_static_property, pipeline: 'central', meta: 'analytics' }
    job_id = SidekiqWorker.enqueue_at(2.minute.from_now, Central::SyncWorker, sync_params)
    Rails.logger.info("Enqueue contract static data central push  for account: #{Account.current.id}, job_id: [#{job_id}], params: [#{sync_params}]")
  end
end
