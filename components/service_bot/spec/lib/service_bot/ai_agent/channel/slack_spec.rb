# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::AiAgent::Channel::Slack, type: :unit do
  let(:account) { Account.current }
  let(:channel_mappings_cache) { {} }
  let(:ai_agents_cache) { {} }

  let(:channel_handler) do
    described_class.new(account, channel_mappings_cache, ai_agents_cache)
  end

  before do
    account.make_current
  end

  describe '#channel_type' do
    it 'returns SLACK' do
      expect(channel_handler.send(:channel_type)).to eq('SLACK')
    end
  end

  describe '#multi_instance?' do
    it 'returns true' do
      expect(channel_handler.send(:multi_instance?)).to be true
    end
  end

  describe '#installed?' do
    context 'when slack app is installed' do
      before do
        allow(account).to receive(:slack_app).and_return(double('SlackApp'))
      end

      it 'returns true' do
        expect(channel_handler.send(:installed?)).to be true
      end
    end

    context 'when slack app is not installed' do
      before do
        allow(account).to receive(:slack_app).and_return(nil)
      end

      it 'returns false' do
        expect(channel_handler.send(:installed?)).to be false
      end
    end
  end

  describe '#instances' do
    let(:workspace) { double('Workspace', remote_integratable_id: 'W123', workspace_name: 'Test Workspace') }

    before do
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([workspace])
    end

    it 'returns workspaces from WorkspaceResource' do
      expect(channel_handler.send(:instances)).to eq([workspace])
    end

    it 'caches the result' do
      channel_handler.send(:instances)
      channel_handler.send(:instances)
      expect(ServiceBot::Slack::WorkspaceResource).to have_received(:all).once
    end
  end

  describe '#instance_id' do
    let(:workspace) { double('Workspace', remote_integratable_id: 'W0123456789') }

    it 'returns workspace remote_integratable_id' do
      expect(channel_handler.send(:instance_id, workspace)).to eq('W0123456789')
    end
  end

  describe '#instance_name' do
    context 'when workspace has name' do
      let(:workspace) { double('Workspace', workspace_name: 'ACME Corp', remote_integratable_id: 'W123') }

      it 'returns workspace_name' do
        expect(channel_handler.send(:instance_name, workspace)).to eq('ACME Corp')
      end
    end

    context 'when workspace has no name' do
      let(:workspace) { double('Workspace', workspace_name: nil, remote_integratable_id: 'W123') }

      it 'returns remote_integratable_id as fallback' do
        expect(channel_handler.send(:instance_name, workspace)).to eq('W123')
      end
    end
  end

  describe '#extra_instance_fields' do
    let(:workspace) { double('Workspace', remote_integratable_id: 'W123', workspace_name: 'Test') }

    context 'when CurrentWorkspace.new raises' do
      before do
        allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).and_raise(StandardError.new('workspace lookup failed'))
      end

      it 'returns upgrade_available false' do
        expect(channel_handler.send(:extra_instance_fields, workspace)).to eq({ upgrade_available: false })
      end

      it 'logs a warning' do
        expect(Rails.logger).to receive(:warn).with(
          a_string_including('Error checking upgrade_available for slack workspace', 'SLACK', 'workspace lookup failed')
        )
        channel_handler.send(:extra_instance_fields, workspace)
      end
    end
  end

  describe '#extra_instance_fields' do
    let(:workspace) { double('Workspace', remote_integratable_id: 'W123') }

    context 'when CurrentWorkspace raises an error' do
      before do
        allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).and_raise(StandardError, 'connection timeout')
      end

      it 'returns upgrade_available false' do
        result = channel_handler.send(:extra_instance_fields, workspace)
        expect(result).to eq({ upgrade_available: false })
      end
    end
  end

  describe '#build_channel' do
    let(:workspace) { double('Workspace', remote_integratable_id: 'W123', workspace_name: 'Test') }

    let(:current_workspace) { instance_double(ServiceBot::Slack::CurrentWorkspace, upgrade_available?: false, virtual_agent_enabled?: true) }

    before do
      allow(account).to receive(:slack_app).and_return(double('SlackApp'))
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([workspace])
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).and_return(current_workspace)
    end

    it 'returns correct structure' do
      result = channel_handler.build_channel

      expect(result[:type]).to eq('slack')
      expect(result[:multi_instance]).to be true
      expect(result[:installed]).to be true
      expect(result[:va_enabled]).to be true
    end

    it 'returns va_enabled false when no workspace has VA enabled' do
      allow(current_workspace).to receive(:virtual_agent_enabled?).and_return(false)

      result = channel_handler.build_channel

      expect(result[:va_enabled]).to be false
    end

    context 'when not installed' do
      before do
        allow(account).to receive(:slack_app).and_return(nil)
      end

      it 'returns not_installed status with empty instances' do
        result = channel_handler.build_channel

        expect(result[:installed]).to be false
        expect(result[:instances]).to eq([])
      end
    end
  end

  describe '#va_enabled?' do
    let(:workspace_a) { double('Workspace', remote_integratable_id: 'W1', workspace_name: 'Team A') }
    let(:workspace_b) { double('Workspace', remote_integratable_id: 'W2', workspace_name: 'Team B') }

    before do
      allow(account).to receive(:slack_app).and_return(double('SlackApp'))
      allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([workspace_a, workspace_b])
    end

    it 'returns true when any workspace has VA enabled' do
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'W1')
        .and_return(instance_double(ServiceBot::Slack::CurrentWorkspace, virtual_agent_enabled?: false))
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'W2')
        .and_return(instance_double(ServiceBot::Slack::CurrentWorkspace, virtual_agent_enabled?: true))

      expect(channel_handler.send(:va_enabled?)).to be true
    end

    it 'returns false when no workspace has VA enabled' do
      va_disabled = instance_double(ServiceBot::Slack::CurrentWorkspace, virtual_agent_enabled?: false)
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'W1').and_return(va_disabled)
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'W2').and_return(va_disabled)

      expect(channel_handler.send(:va_enabled?)).to be false
    end

    it 'logs a warning and continues when virtual_agent_enabled? raises for a workspace' do
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'W1')
        .and_raise(StandardError.new('slack API error'))
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: 'W2')
        .and_return(instance_double(ServiceBot::Slack::CurrentWorkspace, virtual_agent_enabled?: true))

      expect(Rails.logger).to receive(:warn).with(
        a_string_including('Error checking virtual_agent for slack workspace', 'SLACK', 'slack API error')
      )

      expect(channel_handler.send(:va_enabled?)).to be true
    end

    context 'when there are no workspace resources' do
      before do
        allow(ServiceBot::Slack::WorkspaceResource).to receive(:all).and_return([])
        allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(no_args)
          .and_return(instance_double(ServiceBot::Slack::CurrentWorkspace, virtual_agent_enabled?: true))
      end

      it 'falls back to account-level slack app config' do
        expect(channel_handler.send(:va_enabled?)).to be true
      end
    end
  end
end
