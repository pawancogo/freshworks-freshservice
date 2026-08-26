# frozen_string_literal: true
module GettingStarted
  module AccountOnboardingHelper
    include GettingStarted::AccountOnboardingSteps
    include GettingStarted::OnboardingHelper

    private

    # Retrieve all the steps based on account segment and industry.
    def fetch_all_steps
      {
        onboarding: compute_steps(AccountOnboardingSteps.onboarding, progress_config['onboarding']),
        recommended_features: compute_steps(AccountOnboardingSteps.recommended_features, progress_config['recommended_features']),
        more_recommendations: compute_steps(AccountOnboardingSteps.more_recommendations, progress_config['more_recommendations'])
      }
    end

    # sample response: {"onboarding": { "setup_email": false }, "recommended_features": { "ticketing": { "create_ticket": false, "resolve_ticket": true } } }
    def compute_steps(steps, config_data)
      steps.each_with_object({}) do |(step, value), computed_step|
        if value.is_a?(Hash) && value.any? { |_, v| v.is_a?(Hash) }
          step_value = compute_steps(value, config_data&.dig(step))
          computed_step[step] = step_value unless step_value.empty?
        else
          next unless personalization_criteria_met?(value)
          computed_step[step] = config_data&.dig(step).present?
        end
      end
    end

    def personalization_criteria_met?(field)
      msp_industry?(field) || (field[:feature] && field[:industry].include?(industry) && field[:segment].include?(segment))
    end
    # Check if the industry is managed_services_provider and hide hippa recommendation
    def msp_industry?(field)
      industry == 'managed_services_provider' && field[:industry] != ['healthcare']
    end

    def change_to_new_url
      ServiceObjects::Account::ChangeUrl.new(params[:old_url], params[:new_url]).perform
    end

    def validate_url_change?
      params[:new_url].present? && params[:old_url].present? && !params[:old_url].eql?("#{params[:new_url]}.#{AppConfig[:base_domain][Rails.env]}")
    end

    def rebrand_helpdesk
      main_portal = Account.current.main_portal
      main_portal.name = params[:name] if params[:name].present?
      main_portal.save!
    end

    def group_steps_by_completion_status(steps_hash: fetch_all_steps, completed_steps: [], incomplete_steps: [])
      steps_hash.each do |key, value|
        if value.is_a?(Hash)
          # Recursively call the method to process nested steps - Ex: { recommended_features: { ticketing: {create_ticket: true} }, onboarding: {setup_email: false} }
          group_steps_by_completion_status(steps_hash: value, completed_steps: completed_steps, incomplete_steps: incomplete_steps)
        else
          (value ? completed_steps : incomplete_steps) << key # completed_steps: [create_ticket], incomplete_steps: [setup_email]
        end
      end
      {completed_steps: completed_steps, incomplete_steps: incomplete_steps}
    end
  end
end
