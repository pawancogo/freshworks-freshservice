# frozen_string_literal: true
class MultiAccountMspFeature < Features::Feature
  validate :business_agent_presence, on: :create
  after_commit :block_org_transfer, if: -> { account.cloned_account? }

  private

  def business_agent_presence
    errors.add(:base, 'Msp mode cannot be enabled if we have business agents Addons') if account.business_agent_type_addon?
    errors.add(:base, 'Msp mode cannot be enabled if account is in essentials plan') if account.esm_cloud_type?
  end

  def block_org_transfer
    account.block_org_transfer(account.organisation_domain)
  end
end
