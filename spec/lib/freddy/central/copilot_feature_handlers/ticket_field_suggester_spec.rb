# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Central::CopilotFeatureHandlers::TicketFieldSuggester, type: :unit do
  let(:account) { instance_double(Account, id: 1) }
  let(:user) { instance_double(User, id: 1, name: 'Agent') }
  let(:push_to_central) { instance_double(Freddy::Central::PushToCentral) }
  let(:handler) { described_class.new(account: account) }
  let(:tfs_name) { Freddy::CopilotConstants::CENTRAL_FEATURE_MAPPING[:ticket_field_suggester] }

  before do
    allow(account).to receive(:tfs_unification?).and_return(true)
    allow(account).to receive(:freddy_copilot_addon?).and_return(true)
    allow(account).to receive(:freddy_migration_enterprise_addon?).and_return(false)
    allow(User).to receive(:current).and_return(user)
    allow(Freddy::Central::PushToCentral).to receive(:new).with(account: account, user: user).and_return(push_to_central)
    allow(push_to_central).to receive(:dispatch_feature_event)
  end

  describe '#call' do
    it 'does not dispatch when tfs_unification? is false' do
      allow(account).to receive(:tfs_unification?).and_return(false)

      handler.call(action: 'update')

      expect(push_to_central).not_to have_received(:dispatch_feature_event)
    end

    it 'does not dispatch create when freddy_copilot_addon? is false' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)

      handler.call(action: :create)

      expect(push_to_central).not_to have_received(:dispatch_feature_event)
    end

    it 'does not dispatch update when freddy_copilot_addon? is false' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)

      handler.call(action: :update)

      expect(push_to_central).not_to have_received(:dispatch_feature_event)
    end

    it 'dispatch create when freddy_migration_enterprise_addon? is true' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)
      allow(account).to receive(:freddy_migration_enterprise_addon?).and_return(true)

      handler.call(action: :create)

      expect(push_to_central).to have_received(:dispatch_feature_event)
    end

    it 'dispatch update when freddy_migration_enterprise_addon? is true' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)
      allow(account).to receive(:freddy_migration_enterprise_addon?).and_return(true)

      handler.call(action: :update)

      expect(push_to_central).to have_received(:dispatch_feature_event)
    end

    it 'dispatches destroy when freddy_copilot_addon? is false (e.g. plan downgrade)' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)

      handler.call(action: :destroy)

      expect(push_to_central).to have_received(:dispatch_feature_event).with(
        action: :destroy,
        feature_name: tfs_name,
        enabled: false
      )
    end

    it 'dispatches create with enabled from FreddyConfigs' do
      allow(FreddyConfigs).to receive(:ticket_field_suggester_enabled?).and_return(true)

      handler.call(action: :create)

      expect(FreddyConfigs).to have_received(:ticket_field_suggester_enabled?)
      expect(push_to_central).to have_received(:dispatch_feature_event).with(
        action: :create,
        feature_name: tfs_name,
        enabled: true
      )
    end

    it 'dispatches create with enabled false when ticket_field_suggester is disabled' do
      allow(FreddyConfigs).to receive(:ticket_field_suggester_enabled?).and_return(false)

      handler.call(action: :create)

      expect(push_to_central).to have_received(:dispatch_feature_event).with(
        action: :create,
        feature_name: tfs_name,
        enabled: false
      )
    end

    it 'stringifies the action to a symbol and syncs update enabled state from FreddyConfigs' do
      allow(FreddyConfigs).to receive(:ticket_field_suggester_enabled?).and_return(true)

      handler.call(action: 'update')

      expect(FreddyConfigs).to have_received(:ticket_field_suggester_enabled?)
      expect(push_to_central).to have_received(:dispatch_feature_event).with(
        action: :update,
        feature_name: tfs_name,
        enabled: true
      )
    end

    it 'dispatches update with enabled false when ticket_field_suggester is disabled' do
      allow(FreddyConfigs).to receive(:ticket_field_suggester_enabled?).and_return(false)

      handler.call(action: :update)

      expect(push_to_central).to have_received(:dispatch_feature_event).with(
        action: :update,
        feature_name: tfs_name,
        enabled: false
      )
    end

    it 'dispatches destroy with enabled false' do
      handler.call(action: :destroy)

      expect(push_to_central).to have_received(:dispatch_feature_event).with(
        action: :destroy,
        feature_name: tfs_name,
        enabled: false
      )
    end
  end
end
