# frozen_string_literal: true
require 'spec_helper'

RSpec.describe UserLoadConfig, type: :model do

  before do
    @account.make_current
    @it_agent = add_test_agent(@account, role: Role.find_by(name: 'IT Agent').id, license_type: Agent.license_types['it_agent'])
    @user = @it_agent
    @user_load_config = @user.workload_configs.new(module_name: 'ticket', load_limit: 5)
    @user_load_config.save!
  end

  let(:account) { @account }
  let(:user) { @user }
  let(:user_load_config) { @user_load_config }

  describe 'enums and constants' do
    it 'has correct module_name enum values' do
      expect(UserLoadConfig.module_names).to include('ticket' => 1)
    end

    it 'has correct supported module types' do
      expect(UserLoadConfig::MODULE_TYPES_SUPPORTED).to eq(['ticket'])
    end

    it 'has correct default load limit' do
      expect(UserLoadConfig::DEFAULT_LOAD_LIMIT).to eq(5)
    end
  end

  describe 'delegations' do
    it 'delegates helpdesk_agent? to user' do
      allow(user).to receive(:helpdesk_agent?).and_return(true)
      expect(user_load_config.helpdesk_agent?).to be true
    end
  end

  describe 'AssociationUpdater concern integration' do
    it 'includes AssociationUpdater concern' do
      expect(UserLoadConfig.included_modules).to include(Itil::Public::Concerns::AssociationUpdater)
    end

    it 'has association_updated_parent_entity configured' do
      expect(UserLoadConfig.association_updated_parent_entity).to eq(:user)
    end

    it 'has update_assoc_record_if configured' do
      expect(UserLoadConfig.update_assoc_record_if).to be_a(Proc)
    end

    it 'has push_updated_at_to_central configured' do
      expect(UserLoadConfig.push_updated_at_to_central).to be true
    end
  end

  describe '#push_parent_entity_changes_to_central' do

    it 'calls push_association_to_central on user.agent' do
      expect(user.agent).to receive(:push_association_to_central)
      user_load_config.send(:push_parent_entity_changes_to_central)
    end

  end

  describe '#push_agent_changes_to_central?' do
    context 'when user is a helpdesk agent' do
      before do
        allow(user_load_config).to receive(:helpdesk_agent?).and_return(true)
      end

      it 'returns true when skip_association_update is false' do
        allow(Account).to receive(:current).and_return(double(route_iq_enabled?: true))
        user_load_config.skip_association_update = false
        expect(user_load_config.send(:push_agent_changes_to_central?)).to be true
      end

      it 'returns false when skip_association_update is true' do
        user_load_config.skip_association_update = true
        expect(user_load_config.send(:push_agent_changes_to_central?)).to be false
      end
    end

    context 'when user is not a helpdesk agent' do
      before do
        allow(user_load_config).to receive(:helpdesk_agent?).and_return(false)
      end

      it 'returns false regardless of skip_association_update' do
        user_load_config.skip_association_update = false
        expect(user_load_config.send(:push_agent_changes_to_central?)).to be false

        user_load_config.skip_association_update = true
        expect(user_load_config.send(:push_agent_changes_to_central?)).to be false
      end
    end
  end

  describe 'callback chain integration' do

    before do
      allow(Account).to receive(:current).and_return(double(route_iq_enabled?: true))
      allow(user_load_config).to receive(:helpdesk_agent?).and_return(true)
      user_load_config.skip_association_update = false
    end

    it 'triggers after_commit callback' do
      expect(user_load_config).to receive(:update_associated_record_updated_at)
      user_load_config.run_callbacks(:commit)
    end
  end

  describe 'full integration flow' do
    before do
      allow(user_load_config).to receive(:helpdesk_agent?).and_return(true)
      user_load_config.skip_association_update = false
    end

    context 'when updating an existing user_load_config' do
      before do
        user_load_config.save!
        @original_updated_at = user.updated_at
        user_load_config.skip_association_update = false
      end

      it 'pushes changes to central system when flag enabled' do
        allow(Account).to receive(:current).and_return(double(route_iq_enabled?: true, id: account.id))
        expect_any_instance_of(Agent).to receive(:push_association_to_central)
        user_load_config.update!(load_limit: 15)
      end

      it 'does not push changes to central system when flag disabled' do
        allow(Account).to receive(:current).and_return(double(route_iq_enabled?: false))
        expect_any_instance_of(Agent).not_to receive(:push_association_to_central)
        user_load_config.update!(load_limit: 15)
      end
    end

    context 'when updating an existing user_load_config last_assigned_at' do
      before do
        user_load_config.save!
        @original_updated_at = user.updated_at
        user_load_config.skip_association_update = false
      end

      it 'pushes changes to route IQ when flag enabled' do
        allow(Account).to receive(:current).and_return(double(route_iq_enabled?: true, id: account.id))
        expect_any_instance_of(Agent).to receive(:push_agent_to_route_iq)
        user_load_config.update!(last_assigned_at: Time.zone.now)
      end

      it 'does not push changes to central system when flag disabled' do
        allow(Account).to receive(:current).and_return(double(route_iq_enabled?: false))
        expect_any_instance_of(Agent).not_to receive(:push_agent_to_route_iq)
        user_load_config.update!(last_assigned_at: Time.zone.now)
      end
    end

  end

  describe 'skip_association_update behavior' do

    before do
      allow(user_load_config).to receive(:helpdesk_agent?).and_return(true)
    end

    context 'when skip_association_update is true' do
      before do
        user_load_config.skip_association_update = true
      end

      it 'does not push changes to central' do
        expect_any_instance_of(Agent).not_to receive(:push_association_to_central)
        user_load_config.update!(load_limit: 25)
      end

      it 'does not update user timestamp' do
        original_updated_at = user.updated_at
        user_load_config.update!(load_limit: 25)
        user.reload

        expect(user.updated_at).to eq(original_updated_at)
      end
    end

    context 'when skip_association_update is false' do
      before do
        allow(Account).to receive(:current).and_return(double(route_iq_enabled?: true, id: account.id))
        user_load_config.skip_association_update = false
      end

      it 'pushes changes to central' do
        expect_any_instance_of(Agent).to receive(:push_association_to_central)
        user_load_config.update!(load_limit: 30)
      end
    end
  end
end
