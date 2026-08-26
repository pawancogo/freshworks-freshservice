# frozen_string_literal: true

class DisplayAlertIntelligenceFeature < Features::Feature
  include ::ModelUtilitiesConcerns::ValidationErrors

  validate :check_trial_account, on: :create

  private

  # dont add feature for trial/restricted accounts
  # This check will be removed during GA
  def check_trial_account
    errors.add(:base, 'Alert Intelligence can be added only for active accounts with insights addon') unless account.subscription_from_cache.active? && account.features_included?(:alert_management) && account.enable_display_alert_intelligence?
  end
end
