# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Trial::SubscriptionTrialExpiryWorker do
  let(:entity_id) { Subscription::Addon.find_by(name: 'Business Agents').id }
  let(:addons_params) { { addons: [{ id: 'business_agents', 'subscription_addon_id' => entity_id }] } }
  let(:create_business_agent) { add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['business_agent']) }

  before(:each) do
    @account.features.send(:business_agent_addon_trial).create
    create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
    create_sub_addon_mapping('Business Agents')
  end

  it 'expiry the trial addon when performed' do
    worker = described_class.new.perform(entity_id: entity_id)
    expect(worker[:status]).to be(:ok)
    expect(@account.reload.subscription_trials.find_by(entity_id: entity_id).expired?).to eq(true)
    expect(@account.addons_from_cache.key?(Trial::Constants::BUSINESS_AGENT)).to eq(false)
  end

  it 'send email notification when trial expires' do
    create_business_agent
    business_agents = @account.full_time_business_agents
    args = { email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:expired], entity_id: entity_id, business_agents: business_agents }
    allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
    Sidekiq::Testing.inline! do
      expect { Trial::AddonNotificationWorker.perform_async(args) }.not_to raise_error
    end
  end
end
