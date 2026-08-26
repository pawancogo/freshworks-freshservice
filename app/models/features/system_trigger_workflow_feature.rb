# frozen_string_literal: true
class SystemTriggerWorkflowFeature < Features::Feature
  after_destroy :remove_system_trigger_workflow

  private

  def remove_system_trigger_workflow
    return unless account.system_trigger_workflow_enabled?
    account.clear_system_trigger_cache
  end
end
