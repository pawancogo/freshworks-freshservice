# frozen_string_literal: true
module GettingStarted
  class AccountOnboardingValidation < ApiValidation
    include GettingStarted::AccountOnboardingSteps
    validate :validate_save_params

    def initialize(params)
      @params = params
      super(params)
    end

    private

    def validate_save_params
      @params.each do |category, steps|
        validate_step(steps, category)
      end
    end

    def validate_step(steps, category)
      category_keys = AccountOnboardingSteps.send(category).keys
      steps.each do |step_key, _step_value|
        errors.add(:invalid_step, 'Invalid step name') unless category_keys.include?(step_key)
      end
    end
  end
end
