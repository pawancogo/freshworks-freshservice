# frozen_string_literal: true
module GettingStarted
  module AccountOnboardingConcern
    include StepCompletionMappingConstants
    include AccountOnboardingHelper

    private

    def can_save_progress?
      Account.current.personalized_onboarding? && Account.current.subscription_from_cache&.trial? && incomplete_steps.include?(get_step_mapping[:step_name])
    end

    def save_onboarding_progress
      data = progress_config
      config_data = data.deep_merge!(construct_progress_data)
      Config.nuo_progress = config_data
    end

    def incomplete_steps
      group_steps_by_completion_status[:incomplete_steps]
    end

    def get_step_mapping
      @step_mapping ||= begin
        if secondary_workspace?
          # Return the first hash where "secondary_workspace"=>true
          secondary_ws_step = controller_mapping.find { |step| step[:secondary_workspace] == true }
          return secondary_ws_step if secondary_ws_step
        end

        # If secondary_workspace? is false or no matching hash with "secondary_workspace"=>true, return default hash
        controller_mapping.find { |step| !step[:secondary_workspace] } || {}
      end
    end

    def controller_mapping
      mapping_key = "#{params["controller"]}##{params["action"]}"
      step_completion_mapping[mapping_key] || []
    end

    def step_completion_mapping
      WorkspaceStrategies::Helpers::AccountOnboarding.fetch('step_completion_mapping')
    end

    def construct_progress_data
      step_details = get_step_mapping
      step_name = step_details[:step_name]
      step_category = step_details[:category]
      sub_category = step_details[:sub_category]
      sub_category_hash = sub_category ? { sub_category => { step_name => true } } : { step_name => true }
      { step_category => sub_category_hash }
    end
  end
end
