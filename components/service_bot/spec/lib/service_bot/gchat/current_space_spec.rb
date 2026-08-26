# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::CurrentSpace, type: :unit do
  let(:gchat_configs) do
    {
      'virtual_agent' => true,
      'channel_id' => 7839866231326600794,
      'version' => '1'
    }
  end
  let(:gchat_app) do
    double(
      'InstalledApplication',
      remote_integratable_id: 'spaces/AAAAtest',
      configs: gchat_configs
    )
  end
  let(:space) { described_class.new }

  before do
    allow(Account.current).to receive(:gchat_app).and_return(gchat_app)
  end

  describe '#remote_integratable_id' do
    it 'returns the remote_integratable_id from the gchat app' do
      expect(space.remote_integratable_id).to eq('spaces/AAAAtest')
    end

    context 'when gchat app is not installed' do
      before { allow(Account.current).to receive(:gchat_app).and_return(nil) }

      it 'returns nil' do
        expect(space.remote_integratable_id).to be_nil
      end
    end
  end

  describe '#virtual_agent_enabled?' do
    it 'returns true when virtual_agent is enabled in configs' do
      expect(space.virtual_agent_enabled?).to be true
    end

    context 'when virtual_agent is not set' do
      let(:gchat_configs) { { 'channel_id' => 123 } }

      it 'returns nil' do
        expect(space.virtual_agent_enabled?).to be_nil
      end
    end
  end

  describe '#channel_id' do
    it 'returns the channel_id from configs' do
      expect(space.channel_id).to eq(7839866231326600794)
    end
  end

  describe '#version' do
    it 'returns the version from configs' do
      expect(space.version).to eq('1')
    end
  end

  describe '#upgrade_available?' do
    context 'when version is less than gchat_install_version' do
      before { allow(ServiceBot).to receive(:gchat_install_version).and_return('2') }

      it 'returns true' do
        expect(space.upgrade_available?).to be true
      end
    end

    context 'when version equals gchat_install_version' do
      before { allow(ServiceBot).to receive(:gchat_install_version).and_return('1') }

      it 'returns false' do
        expect(space.upgrade_available?).to be false
      end
    end

    context 'when version is greater than gchat_install_version' do
      let(:gchat_configs) { { 'version' => '3' } }
      before { allow(ServiceBot).to receive(:gchat_install_version).and_return('2') }

      it 'returns false' do
        expect(space.upgrade_available?).to be false
      end
    end
  end

  describe '#attachment_not_supported?' do
    context 'when version is less than GCHAT_ATTACHMENT_VERSION' do
      let(:gchat_configs) { { 'version' => '0' } }

      it 'returns true' do
        expect(space.attachment_not_supported?).to be true
      end
    end

    context 'when version equals GCHAT_ATTACHMENT_VERSION' do
      let(:gchat_configs) { { 'version' => ServiceBot::GCHAT_ATTACHMENT_VERSION } }

      it 'returns false' do
        expect(space.attachment_not_supported?).to be false
      end
    end
  end

  describe '#gchat_app_gte?' do
    it 'returns true when version >= required_version' do
      expect(space.gchat_app_gte?('1')).to be true
    end

    it 'returns true when version is greater than required_version' do
      expect(space.gchat_app_gte?('0')).to be true
    end

    it 'returns false when version < required_version' do
      expect(space.gchat_app_gte?('2')).to be false
    end
  end

  describe '#configs' do
    it 'returns configs with indifferent access' do
      result = space.configs
      expect(result[:virtual_agent]).to be true
      expect(result['virtual_agent']).to be true
    end

    context 'when gchat app is not installed' do
      before { allow(Account.current).to receive(:gchat_app).and_return(nil) }

      it 'returns empty hash' do
        expect(space.configs).to eq({})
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
        expect(space.configs).to eq({})
      end
    end
  end

  describe 'delegated methods' do
    it 'delegates save! to current_space' do
      expect(gchat_app).to receive(:save!)
      space.save!
    end

    it 'delegates save to current_space' do
      expect(gchat_app).to receive(:save)
      space.save
    end

    it 'delegates configs= to current_space' do
      expect(gchat_app).to receive(:configs=).with({ new: 'config' })
      space.configs = { new: 'config' }
    end
  end
end
