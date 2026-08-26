# frozen_string_literal: true
class ExecutiveInsightsRoleFeature < Features::Feature
  after_commit :create_role, on: [:create]
  after_commit :remove_role, on: [:destroy]

  private

  def create_role
    Rails.logger.info("Enqueuing Executive Insights role creation for account #{account.id}")
    SidekiqWorker.enqueue(ExecutiveInsightsRoleCreationWorker, {})
  end

  def remove_role
    Rails.logger.info("Enqueuing Executive Insights role removal for account #{account.id}")
    SidekiqWorker.enqueue(ExecutiveInsightsRoleDowngradeWorker, {})
  end
end
