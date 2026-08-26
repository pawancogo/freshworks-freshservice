class Admin::TicketWorkflowsController < Admin::WorkflowsController

	layout false

	private

	def reorder_redirect_url
		resource_locator('admin_automators', :index, workflow_type: Workflow::Constants::EVENT_BASED_WF_TYPE ) + "##{module_type}_automators"
  	end

	def reorder_scoper
    	scoper
  	end

	def module_type
		instance_variable_defined?(:@overriden_module_type) ? @overriden_module_type : :ticket
	end

	def scheduled_wf_human_name
		'scheduled ticket automator'
	end

	def event_based_wf_human_name
		'ticket automator'
	end
end
