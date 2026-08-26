# frozen_string_literal: true

module ItilBusinessRuleCore
  class FeatureValidator
    attr_reader :options, :current_account

    def initialize(options = {}, current_account = Account.current)
      @options = options
      @current_account = current_account
    end

    def validate
      business_rules_enabled? && module_specific_validation?
    end

    private

    def business_rules_enabled?
      current_account.business_rules_enabled?
    end

    # can be overriden if needed
    def module_specific_validation?
      true
    end
  end
end
