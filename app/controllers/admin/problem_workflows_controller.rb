class Admin::ProblemWorkflowsController < Admin::WorkflowsController
  before_action { |c| c.requires_feature :itil_modules }
  # todo: BA flag cleanup, below callback checks for account feature too.
  before_action { |c| c.safe_send(:require_workspace_feature, :itil_modules) }

  layout false

  def reorder_scoper
      scoper
  end

	def module_type
    instance_variable_defined?(:@overriden_module_type) ? instance_variable_get(:@overriden_module_type) : :problem
	end

  def scheduled_wf_human_name
    'scheduled problem automator'
  end

  def event_based_wf_human_name
    'problem automator'
  end
end
