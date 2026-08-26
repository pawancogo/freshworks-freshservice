# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Slack::Workspace::Remove do

  let(:params) { { workspace_id: 'ABCD1234', channel_id: 12345 } }
  let(:slack_app) { instance_double(Integrations::InstalledApplication) }
  let(:integrated_resources) { instance_double('ActiveRecord::Relation') }
  let(:integrated_resource) do
    instance_double(
      Integrations::IntegratedResource,
      remote_integratable_id: 'ABCD1234',
      config_data: { 'channel_id' => 12345 }
    )
  end
  let(:test_workspace) do
    instance_double(
      Integrations::IntegratedResource,
      remote_integratable_id: 'W1AWWED',
      config_data: { 'channel_id' => 12945 }
    )
  end
  let(:collab_setting)  { { slack: { enabled: true, workspace_id: 'ABCD1234' } } }
  let(:config_instance) do
    instance_double(::Config, config: collab_setting, 'config=': nil, save!: true)
  end

  before do
    allow(Account).to receive(:current).and_return(instance_double(Account, slack_app: slack_app))
    allow(slack_app).to receive(:integrated_resources).and_return(integrated_resources)
    allow(integrated_resources).to receive(:find_by).with(remote_integratable_id: 'ABCD1234').and_return(integrated_resource)
    allow(integrated_resources).to receive(:reload).and_return([integrated_resource])
    allow(ServiceBot::AiAgent::Services::ChannelMappingCleanupService).to receive(:new).and_return(
      instance_double(ServiceBot::AiAgent::Services::ChannelMappingCleanupService, call: nil)
    )
  end

  describe '#call' do
    context 'when workspace_id is present' do
      it 'destroys specific_workspace' do
        allow(integrated_resource).to receive(:destroy)
        expect(integrated_resource).to receive(:destroy)
        expect(slack_app).not_to receive(:destroy)
        remove_workspace = described_class.new(params: params)
        expect(remove_workspace).to receive(:update_collaboration_config)
        remove_workspace.call
      end
    end

    context 'when workspace_id is nil' do
      let(:workspace_id) { nil }
      context 'when slack_app is present' do
        it 'destroys slack_app' do
          expect(slack_app).to receive(:destroy)
          remove_workspace = described_class.new(params: {})
          remove_workspace.call
        end
      end

      context 'when slack_app is nil' do
        let(:slack_app) { nil }
        it 'does not destroy' do
          expect(slack_app).not_to receive(:destroy)
          remove_workspace = described_class.new(params: {})
          remove_workspace.call
        end
      end

    end

    context 'when an integrated resource exists' do
      it 'destroys the integrated resource and does not destroy the slack_app if there are other integrated resources' do
        allow(integrated_resource).to receive(:destroy)
        expect(integrated_resource).to receive(:destroy)
        expect(slack_app).not_to receive(:destroy)
        remove_workspace = described_class.new(params: params)
        expect(remove_workspace).to receive(:update_collaboration_config)
        remove_workspace.call
      end
    end

    context 'when it is the only remaining workspace' do
      it 'destroys the slack_app along with the integrated resource' do
        allow(integrated_resource).to receive(:destroy)
        allow(integrated_resources).to receive(:reload).and_return([])
        expect(integrated_resource).to receive(:destroy)
        expect(slack_app).to receive(:destroy)
        remove_workspace = described_class.new(params: params)
        expect(remove_workspace).to receive(:update_collaboration_config)
        remove_workspace.call
      end
    end

    context 'when the channel ID is invalid' do
      it 'does not delete any resource' do
        allow(integrated_resource).to receive(:destroy)
        allow(integrated_resources).to receive(:reload).and_return([integrated_resources])
        expect(integrated_resource).not_to receive(:destroy)
        remove_workspace = described_class.new(params: {workspace_id: 'ABCD1234', channel_id: 796543})
        remove_workspace.call
      end
    end

    context 'when the channel ID is not present' do
      it 'destroys integrated resource since call invoke from uninstall' do
        allow(integrated_resource).to receive(:destroy)
        allow(integrated_resources).to receive(:reload).and_return([integrated_resources])
        expect(integrated_resource).to receive(:destroy)
        remove_workspace = described_class.new(params: {workspace_id: 'ABCD1234', channel_id: nil})
        expect(remove_workspace).to receive(:update_collaboration_config)
        remove_workspace.call

      end
    end

    context 'when no integrated resource is found' do
      it 'does not call destroy on any resource' do
        integrated_resources = instance_double('ActiveRecord::Relation', reload: [], empty?: true, to_a: [])
        allow(slack_app).to receive(:integrated_resources).and_return(integrated_resources)
        allow(integrated_resources).to receive(:find_by).with(remote_integratable_id: 'ABCD1234').and_return(nil)
        expect(integrated_resource).not_to receive(:destroy)
        expect(slack_app).not_to receive(:destroy)
        remove_workspace = described_class.new(params: {workspace_id: 'ABCD1234', channel_id: 12345})
        remove_workspace.call
      end
    end

    context 'when primary workspace is deleted' do
      it 'disable the collab settings' do
        allow(integrated_resources).to receive(:first).and_return(integrated_resource)
        allow(Config).to receive(:collaboration).and_return(config_instance)
        allow(integrated_resource).to receive(:destroy)
        remove_workspace = described_class.new(params: params)
        expect(remove_workspace).to receive(:last_workspace_deleted?).and_return(false)
        expect(config_instance).to receive(:config=) do |val|
          expect(val[:slack][:enabled]).to eq(false)
          expect(val[:slack][:workspace_id]).to be(nil)
        end
        remove_workspace.call
      end
    end

    context 'when other workspace than primary is deleted' do
      it 'doesnt not disable the collab config setting' do
        params = {workspace_id: 'W1AWWED', channel_id: 12945 }
        allow(test_workspace).to receive(:destroy)
        allow(integrated_resources).to receive(:first).and_return(integrated_resource)
        allow(Config).to receive(:collaboration).and_return(config_instance)
        remove_workspace = described_class.new(params: params)
        expect(remove_workspace).to receive(:last_workspace_deleted?).and_return(false)
        expect(remove_workspace).to receive(:valid_channel_id?).and_return(true)
        expect(remove_workspace).to receive(:integrated_resource).and_return(test_workspace)
        expect(config_instance).not_to receive(:config=)
        expect(config_instance).not_to receive(:save!)
        remove_workspace.call
      end
    end

    context 'ai agent channel mapping cleanup' do
      let(:cleanup_service) { instance_double(ServiceBot::AiAgent::Services::ChannelMappingCleanupService, call: nil) }

      it 'cleans up mappings for the specific workspace when workspace_id is present' do
        allow(integrated_resource).to receive(:destroy)
        expect(ServiceBot::AiAgent::Services::ChannelMappingCleanupService).to receive(:new).with(
          channel_type: :SLACK, channel_instance_id: 'ABCD1234'
        ).and_return(cleanup_service)
        expect(cleanup_service).to receive(:call)
        remove_workspace = described_class.new(params: params)
        expect(remove_workspace).to receive(:update_collaboration_config)
        remove_workspace.call
      end

      it 'cleans up all slack mappings when workspace_id is nil and entire app is destroyed' do
        expect(ServiceBot::AiAgent::Services::ChannelMappingCleanupService).to receive(:new).with(
          channel_type: :SLACK
        ).and_return(cleanup_service)
        expect(cleanup_service).to receive(:call)
        expect(slack_app).to receive(:destroy)
        described_class.new(params: {}).call
      end

      it 'cleans up mappings for workspace when last workspace is deleted' do
        allow(integrated_resource).to receive(:destroy)
        allow(integrated_resources).to receive(:reload).and_return([])
        expect(ServiceBot::AiAgent::Services::ChannelMappingCleanupService).to receive(:new).with(
          channel_type: :SLACK, channel_instance_id: 'ABCD1234'
        ).and_return(cleanup_service)
        expect(cleanup_service).to receive(:call)
        remove_workspace = described_class.new(params: params)
        expect(remove_workspace).to receive(:update_collaboration_config)
        expect(slack_app).to receive(:destroy)
        remove_workspace.call
      end
    end
  end
end
