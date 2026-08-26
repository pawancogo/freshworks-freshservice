# frozen_string_literal: true
class ExplorePlan::RollbackUpgradedTrialSubscriptionWorker < BaseWorker
  sidekiq_options queue: :explore_plan, retry: 2

  def perform(_args)
    ExplorePlan::RollbackUpgradedTrialSubscription.new.initiate_rollback
  end
end
