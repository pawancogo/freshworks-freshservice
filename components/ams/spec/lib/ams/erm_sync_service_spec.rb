# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::ErmSyncService do
  describe '#perform' do
    it 'calls sync_flags' do
      expect(subject).to receive(:sync_flags)
      subject.perform
    end
  end

  describe '#sync_flags' do
    let(:proxy_service) { instance_double('ProxyService') }

    before do
      allow(Ams::ProxyService).to receive(:new).and_return(proxy_service)
      allow(proxy_service).to receive(:perform)
    end

    it 'calls ProxyService with the correct arguments' do
      expect(proxy_service).to receive(:perform)
      subject.send(:sync_flags)
    end
  end

  describe '#payload' do
    it 'returns the correct payload' do
      allow(subject).to receive(:ams_temp_flags).and_return({ flag_key: 'flag_value' })
      expected_payload = { Ams::Constants::PAYLOAD_KEY[:flags] => { flag_key: 'flag_value' } }
      expect(subject.send(:payload)).to eq(expected_payload)
    end
  end

  describe '#erm_sync_url' do
    it 'returns the correct erm_sync_url' do
      allow(subject).to receive(:ams_account_config).and_return(ams_account_id: '123')
      expected_url = Ams::Constants::CHANNEL_ENDPOINTS[:erm_sync] % { a_id: '123' }
      expect(subject.send(:erm_sync_url)).to eq(expected_url)
    end
  end

  describe '#ams_temp_flags' do
    it 'returns the correct ams_temp_flags' do
      allow(Account).to receive_message_chain(:current, :account_additional_settings, :flags)
        .and_return({ flag_key: 'flag_value', other_flag: 'other_value' })
      allow(Ams).to receive(:temp_flags).and_return([:flag_key])
      expect(subject.send(:ams_temp_flags)).to eq({ flag_key: 'flag_value' })
    end
  end
end
