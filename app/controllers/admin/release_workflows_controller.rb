class Admin::ReleaseWorkflowsController < Admin::WorkflowsController
	
	before_action { |c| c.requires_feature :itil_modules }
	# todo: BA flag cleanup, below callback checks for account feature too.
	before_action { |c| c.safe_send(:require_workspace_feature, :itil_modules) }

	layout false
	
	private

	def reorder_scoper
      scoper
	end

	def module_type
		:release
	end

	def scheduled_wf_human_name
		'scheduled release automator'
	end

	def event_based_wf_human_name
		'release automator'
	end
end
