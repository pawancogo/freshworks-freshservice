# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ServiceBot::Slack::FeatureConfigs do
  let(:workspace_id) { 'T12345678' }
  let(:account_double) { instance_double('Account', slack_app: double(Integrations::InstalledApplication), mee_va_legacy_cx?: false, va_summarize_enabled?: true, users: users_double, id: 1) }
  let(:slack_app_double) { instance_double('SlackApp', configs: { testing_group: { users: [1, 2] } }) }
  let(:workspace_resource_double) do
    instance_double('ServiceBot::Slack::WorkspaceResource',
      configs: {
        workspace_name: 'TestWorkspace',
        channel_id: 12345,
        notifications: {
          ticket_status_change: true,
          ticket_reply: true,
          sr_approval: true,
          change_approval: true
        },
        virtual_agent: true
      }
    )
  end
  let(:users_double) { [instance_double('User', id: 1, name: 'Alice', email: 'alice@example.com', agent?: true, avatar_url: 'avatar1.jpg')] }

  before do
    allow(Account).to receive(:current).and_return(account_double)
    allow(ServiceBot::Slack::WorkspaceResource).to receive(:new).and_return(workspace_resource_double)
    allow(Config).to receive(:collaboration).and_return(instance_double('Config', config: { slack: { enabled: true, workspace_id: workspace_id } }))
  end

  describe '#call' do
    it 'returns feature configurations for Slack features' do
      feature_configs = ServiceBot::Slack::FeatureConfigs.new(params: { workspace_id: workspace_id }).call
      expect(feature_configs).to include(
        { name: 'virtual_agent', configs: a_hash_including(:whitelisted_groups, :legacy_va_customer, :opt_for_advance_va) },
        { name: 'collaborate', configs: { enabled: true } }
      )
    end
  end
end
