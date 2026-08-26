# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Scripts::FsBot, type: :worker do
  let(:worker) { described_class.new }
  let(:base_args) do
    {
      'display_id' => 123,
      'devops_account' => 'test-account.freshservice.com',
      'requester_id' => 'test@example.com',
      'subject' => 'Test Subject',
      'custom_fields' => {
        'account_id' => '456',
        'confirm_account_id' => '456',
        'account_domain' => 'test.freshservice.com'
      },
      'file' => 'test_script.rb'
    }
  end

  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :scripts }
  end

  describe '#perform' do
    let(:service_instance) { instance_double(Scripts::FsBotService) }
    let(:service_result) { { message: 'Success' } }

    before do
      allow(Scripts::FsBotService).to receive(:new).with(base_args).and_return(service_instance)
      allow(service_instance).to receive(:execute).and_return(service_result)
    end

    it 'delegates to FsBotService' do
      expect(Scripts::FsBotService).to receive(:new).with(base_args)
      expect(service_instance).to receive(:execute)

      result = worker.perform(base_args)
      expect(result).to eq(service_result)
    end

    context 'when service raises an error' do
      let(:error_message) { 'Service error' }

      before do
        allow(service_instance).to receive(:execute).and_raise(StandardError.new(error_message))
      end

      it 'allows error to propagate' do
        expect { worker.perform(base_args) }.to raise_error(StandardError, error_message)
      end
    end
  end
end
