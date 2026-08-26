# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Trial::AddonNotificationWorker do
  let(:worker) { described_class.new }

  describe 'Trial Notifications' do
    context '#perform' do
      let(:subscription_billing_id) { Subscription::Addon.find_by(name: 'Business Agents').id }

      before do
        create_addon_trial('Business Agents', Trial::Constants::TRIAL_STATUSES[:active])
        create_sub_addon_mapping('Business Agents')
        @account.clear_addons_from_cache
      end

      it 'should calls send_notification method' do
        allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
        args = { entity_id: subscription_billing_id, email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:activated] }
        Sidekiq::Testing.inline! do
          expect { described_class.perform_async(args) }.not_to raise_error
        end
      end

      it 'should send expiry notification to business agents' do
        @business_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['business_agent'])
        allow_any_instance_of(Account).to receive(:organisation).and_return(@account)
        args = { entity_id: subscription_billing_id, email_action: Trial::AddonEmailConstants::EMAIL_ACTIONS[:expired], buisness_agent_ids: [@business_agent.id] }
        Sidekiq::Testing.inline! do
          expect { described_class.perform_async(args) }.not_to raise_error
        end
      end
    end
  end
end
