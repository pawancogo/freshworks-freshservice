# frozen_string_literal:true
class WorkflowOrchestrationFeature < Features::Feature
  include Reports::Freshvisuals::ConfigPublisher
  include Metering::Helper

  # after_commit is not needed since we dont need to reset the count during feature create and destroy
  def trigger_post_signup_callbacks
    populate_workflow_trans_limit
  end

  private

  def populate_workflow_trans_limit
    subscription = account.subscription
    plan_name = account.plan_name.to_s.camelcase.to_sym
    free_transaction = FREE_UNIT[:orchestration][plan_name] * subscription.renewal_period
    metering_method(:orchestration, :update_trans_count, :total_transaction, free_transaction, 0)
    metering_method(:orchestration, :update_trans_count, :used_transaction_count, 0, 0)
  end
end
