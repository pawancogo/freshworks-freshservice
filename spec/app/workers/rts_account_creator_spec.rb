# frozen_string_literal: true
require 'spec_helper'

RSpec.describe RtsAccountCreator do
  let(:worker) { RtsAccountCreator.new }

  describe '#perform' do
    it 'saves RTS' do
      allow(BaseRedis).to receive(:key_exists?).and_return(false)
      expect(worker).to receive(:save_rts)
      expect(worker).not_to receive(:enable_conversational_ui)
      expect(worker).to receive(:iris_rts_mapping)
      worker.perform({})
    end
  end

  describe '#rts_account' do
    let(:rts_account_instance) { instance_double(RtsAccount, id: 'test_acc_id', key: 'test_key') }

    before do
      allow(RtsAccount).to receive(:new).and_return(rts_account_instance)
      allow(rts_account_instance).to receive(:register)
    end

    it 'creates an RtsAccount with ConvUiConfig values and registers it' do
      result = worker.send(:rts_account)

      expect(RtsAccount).to have_received(:new).with(
        host: ConvUiConfig['rts_api_url'],
        app_id: ConvUiConfig['rts_app_id'],
        app_secret: ConvUiConfig['rts_app_secret']
      )
      expect(rts_account_instance).to have_received(:register)
      expect(result).to eq(rts_account_instance)
    end

  end
end
