# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyRegisterWorker, type: :worker do
  describe 'sidekiq configuration' do
    it 'queues on freshchannel_config with limited retries' do
      expect(described_class.sidekiq_options_hash['queue']).to eq(:freshchannel_config)
      expect(described_class.sidekiq_options_hash['retry']).to eq(1)
    end
  end

  describe '#perform' do
    it 'calls Freddy::Updater with install action and the given application_name' do
      updater = double('Freddy::Updater', call: true)

      expect(IntegrationServices::Services::Freddy::Updater).to receive(:new).with(
        action: :install,
        application_name: 'gchat'
      ).and_return(updater)
      expect(updater).to receive(:call)

      described_class.new.perform(application_name: 'gchat')
    end

    context 'when application_name is missing from args' do
      it 'still invokes Freddy::Updater with application_name nil' do
        updater = double('Freddy::Updater', call: true)

        expect(IntegrationServices::Services::Freddy::Updater).to receive(:new).with(
          action: :install,
          application_name: nil
        ).and_return(updater)
        expect(updater).to receive(:call)

        described_class.new.perform({})
      end
    end
  end
end
