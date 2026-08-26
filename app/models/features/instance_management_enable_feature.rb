# frozen_string_literal: true
class InstanceManagementEnableFeature < Features::Feature
  validate :check_valid_account, on: :create

  private

  def check_valid_account
    errors.add(:base, 'InstanceManagementEnable can be added only for accounts with instance_management feature') unless account_valid?
  end

  def account_valid?
    account.features.find_by(type: 'InstanceManagementFeature').present? && (account.subscription_from_cache.active? || (account.cloned_account? && !account.detached_clone_account?))
  end

  def self.required_features
    [InstanceManagementFeature]
  end
end
