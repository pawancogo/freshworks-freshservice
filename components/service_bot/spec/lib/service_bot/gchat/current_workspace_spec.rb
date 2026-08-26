# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::CurrentWorkspace, type: :unit do
  let(:inputs) do
    {
      'channel_id' => 7839866231326600794,
      'version' => '1'
    }
  end
  let(:gchat_configs) do
    {
      'virtual_agent' => true,
      'inputs' => inputs
    }
  end
  let(:gchat_app) do
    double(
      'InstalledApplication',
      remote_integratable_id: 'spaces/AAAAtest',
      configs: gchat_configs
    )
  end
  let(:workspace) { described_class.new }

  before do
    allow(Account.current).to receive(:gchat_app).and_return(gchat_app)
  end

  describe '#initialize' do
    it 'accepts an optional workspace_id' do
      ws = described_class.new(workspace_id: 'ws-123')
      expect(ws).to be_a(described_class)
    end

    it 'defaults workspace_id to nil' do
      expect(workspace).to be_a(described_class)
    end
  end

  describe '#remote_integratable_id' do
    it 'returns the remote_integratable_id from the gchat app' do
      expect(workspace.remote_integratable_id).to eq('spaces/AAAAtest')
    end

    context 'when gchat app is not installed' do
      before { allow(Account.current).to receive(:gchat_app).and_return(nil) }

      it 'returns nil' do
        expect(workspace.remote_integratable_id).to be_nil
      end
    end
  end

  describe '#virtual_agent_enabled?' do
    it 'returns true when virtual_agent is enabled in configs' do
      expect(workspace.virtual_agent_enabled?).to be true
    end

    context 'when virtual_agent is not set' do
      let(:gchat_configs) { { 'inputs' => inputs } }

      it 'returns nil' do
        expect(workspace.virtual_agent_enabled?).to be_nil
      end
    end
  end

  describe '#channel_id' do
    it 'returns the channel_id from inputs_config' do
      expect(workspace.channel_id).to eq(7839866231326600794)
    end

    context 'when channel_id is not in inputs' do
      let(:inputs) { { 'version' => '1' } }

      it 'returns nil' do
        expect(workspace.channel_id).to be_nil
      end
    end
  end

  describe '#version' do
    it 'delegates to workspace_version' do
      expect(workspace.version).to eq('1')
    end
  end

  describe '#workspace_version' do
    it 'returns version from inputs_config' do
      expect(workspace.workspace_version).to eq('1')
    end
  end

  describe '#upgrade_available?' do
    context 'when workspace version is less than gchat_install_version' do
      before { allow(ServiceBot).to receive(:gchat_install_version).and_return('2') }

      it 'returns true' do
        expect(workspace.upgrade_available?).to be true
      end
    end

    context 'when workspace version equals gchat_install_version' do
      before { allow(ServiceBot).to receive(:gchat_install_version).and_return('1') }

      it 'returns false' do
        expect(workspace.upgrade_available?).to be false
      end
    end

    context 'when workspace version is greater than gchat_install_version' do
      let(:inputs) { { 'version' => '3' } }
      before { allow(ServiceBot).to receive(:gchat_install_version).and_return('2') }

      it 'returns false' do
        expect(workspace.upgrade_available?).to be false
      end
    end
  end

  describe '#attachment_not_supported?' do
    context 'when workspace version is less than GCHAT_ATTACHMENT_VERSION' do
      let(:inputs) { { 'version' => '0' } }

      it 'returns true' do
        expect(workspace.attachment_not_supported?).to be true
      end
    end

    context 'when workspace version equals GCHAT_ATTACHMENT_VERSION' do
      let(:inputs) { { 'version' => ServiceBot::GCHAT_ATTACHMENT_VERSION } }

      it 'returns false' do
        expect(workspace.attachment_not_supported?).to be false
      end
    end
  end

  describe '#gchat_app_gte?' do
    it 'returns true when workspace version >= required version' do
      expect(workspace.gchat_app_gte?('1')).to be true
    end

    it 'returns true when workspace version is greater than required version' do
      expect(workspace.gchat_app_gte?('0')).to be true
    end

    it 'returns false when workspace version < required version' do
      expect(workspace.gchat_app_gte?('2')).to be false
    end
  end

  describe '#inputs_config' do
    it 'returns the inputs hash from configs with indifferent access' do
      result = workspace.inputs_config
      expect(result[:channel_id]).to eq(7839866231326600794)
      expect(result['channel_id']).to eq(7839866231326600794)
    end

    context 'when configs has no inputs key' do
      let(:gchat_configs) { { 'channel_id' => 999, 'version' => '2' } }

      it 'falls back to configs itself' do
        result = workspace.inputs_config
        expect(result[:channel_id]).to eq(999)
        expect(result[:version]).to eq('2')
      end
    end
  end

  describe '#configs' do
    it 'returns configs with indifferent access' do
      result = workspace.configs
      expect(result[:virtual_agent]).to be true
      expect(result['virtual_agent']).to be true
    end

    context 'when gchat app is not installed' do
      before { allow(Account.current).to receive(:gchat_app).and_return(nil) }

      it 'returns empty hash' do
        expect(workspace.configs).to eq({})
      end
    end

    context 'when gchat app configs is nil' do
      let(:gchat_app) do
        double(
          'InstalledApplication',
          remote_integratable_id: 'spaces/AAAAtest',
          configs: nil
        )
      end

      it 'returns empty hash with indifferent access' do
        expect(workspace.configs).to eq({})
      end
    end
  end

  describe 'delegated methods' do
    it 'delegates save! to current_workspace' do
      expect(gchat_app).to receive(:save!)
      workspace.save!
    end

    it 'delegates save to current_workspace' do
      expect(gchat_app).to receive(:save)
      workspace.save
    end

    it 'delegates configs= to current_workspace' do
      expect(gchat_app).to receive(:configs=).with({ new: 'config' })
      workspace.configs = { new: 'config' }
    end
  end
end
