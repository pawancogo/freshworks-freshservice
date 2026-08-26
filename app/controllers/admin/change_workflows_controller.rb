class Admin::ChangeWorkflowsController < Admin::WorkflowsController
	before_action { |c| c.requires_feature :itil_modules }
	# todo: BA flag cleanup, below callback checks for account feature too.
	before_action { |c| c.safe_send(:require_workspace_feature, :itil_modules) }

	layout false

  def wf_params_hash(options = nil)
    options = super
    options.merge!({ aggregate_conditions: aggregate_conditions }) if Account.current.devops_platform_enabled?
    options
  end

	private

	def reorder_scoper
      scoper
  	end

	def module_type
    instance_variable_defined?(:@overriden_module_type) ? instance_variable_get(:@overriden_module_type) : :change
	end

	def scheduled_wf_human_name
		'scheduled change automator'
	end

	def event_based_wf_human_name
		'change automator'
	end

  def aggregate_conditions
    Va::Constants::WF_AGGREGATE_CONDITIONS.each_with_object({}) do |conditions_array, conditions|
      conditions[conditions_array[0]] = conditions_array[1].map { |id, value| [id, I18n.t(value)] }
    end
  end

  def decode_subconditions(hash)
    super
    hash[:subconditions].symbolize_keys! if hash[:subconditions].present?
  end

  # condition_data
  # {
  #   "any": [ {
  #              ....
  #       "subconditions": {
  #         "all": [
  #           {
  #             "name": "title",
  #             "operator": "contains",
  #             "value": "Test",
  #             "evaluate_on": "work_item",
  #             "multilevel_key": "Work Item Fields",
  #             "multilevel_label": "Work Item Fields.title"
  #           }
  #         ]
  #       }
  #     }
  #   ]
  # }
  # This method is used to remove the unnecessary keys (:evaluate_on, :parent_value, :multilevel_key, :multilevel_label) from the subconditions object before it is sent to the UI
  def edit_subconditions_data(condition_data)
    return if condition_data.blank?
    condition_data.first[1].select { |filter| filter[:subconditions].present? && filter[:subconditions].first[1].present? }.each do |main_condition|
      main_condition[:subconditions].first[1].each do |sub_condition|
        sub_condition.except!(:evaluate_on, :parent_value, :multilevel_key, :multilevel_label)
      end
    end
  end
end
