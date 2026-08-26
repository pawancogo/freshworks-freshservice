# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Slack::CurrentWorkspace do
  let(:workspace_id) { 'workspace_123' }
  let(:workspace_double) do
    double(
      'WorkspaceResource',
      save!: true,
      remote_integratable_id: 'ABCD1234',
      configs: {
        virtual_agent: true,
        channel_id: '12345',
        version: '3'
      }
    )
  end

  let(:account_double) { instance_double('Account') }

  before do
    allow(Account).to receive(:current).and_return(account_double)
    allow(account_double).to receive(:slack_app).and_return(workspace_double)

    allow(ServiceBot::Slack::WorkspaceResource).to receive(:new)
      .with(workspace_id: workspace_id)
      .and_return(workspace_double)

    stub_const('ServiceBot::SLACK_ATTACHMENT_VERSION', 4)
    allow(ServiceBot).to receive(:slack_install_version).and_return(5)
  end

  subject { described_class.new(workspace_id: workspace_id) }

  context 'when multi_slack_workspace is true' do
    let(:is_multi_slack) { true }

    it 'saves the workspace' do
      expect(workspace_double).to receive(:save!)
      subject.save!
    end

    it 'returns the remote_integratable_id' do
      expect(subject.remote_integratable_id).to eq('ABCD1234')
    end

    it 'returns virtual_agent_enabled as true' do
      expect(subject.virtual_agent_enabled?).to be true
    end

    it 'returns the channel_id' do
      expect(subject.channel_id).to eq('12345')
    end

    it 'returns the version' do
      expect(subject.version).to eq('3')
    end

    it 'checks if upgrade is available' do
      expect(subject.upgrade_available?).to be true
    end

    it 'checks if attachment is not supported' do
      expect(subject.attachment_not_supported?).to be true
    end

    it 'returns true if version is greater than or equal to argument' do
      expect(subject.slack_app_gte?(2)).to be true
    end

    it 'returns false if version is less than argument' do
      expect(subject.slack_app_gte?(5)).to be false
    end
  end

  context 'when multi_slack_workspace is false' do
    let(:is_multi_slack) { false }

    it 'uses slack_app instead of workspace' do
      expect(subject.version).to eq('3')
    end
  end

  context 'when workspace is nil' do
    let(:workspace_double) { nil }
    let(:is_multi_slack) { true }

    it 'returns empty configs' do
      expect(subject.configs).to eq({})
    end

    it 'returns nil for remote_integratable_id' do
      expect(subject.remote_integratable_id).to be_nil
    end
  end
end
