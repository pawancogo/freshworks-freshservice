# frozen_string_literal: true

require 'rails_helper'

RSpec.describe UpdateCitadel, type: :worker do
  let(:worker) { described_class.new }
  let(:account_id) { 12345 }
  let(:account_double) { double('Account', id: account_id) }
  let(:args) { { action: 'create_account' } }

  before do
    allow(Account).to receive(:current).and_return(account_double)
    allow(Rails.logger).to receive(:error)
  end

  describe 'sidekiq configuration' do
    it 'uses citadel queue' do
      expect(described_class.get_sidekiq_options['queue']).to eq(:citadel)
    end

    it 'retries 3 times on failure' do
      expect(described_class.get_sidekiq_options['retry']).to eq(3)
    end
  end

  describe '#perform' do
    it 'calls create_account with action arg' do
      expect(worker).to receive(:create_account).with(hash_including(action: 'create_account'))
      worker.perform(args)
    end

    it 'calls update_account with all parameters' do
      update_args = { action: 'update_account', domain: 'new.example.com' }
      expect(worker).to receive(:update_account).with(hash_including(domain: 'new.example.com', action: 'update_account'))
      worker.perform(update_args)
    end

    it 'calls delete_account with action arg' do
      delete_args = { action: 'delete_account' }
      expect(worker).to receive(:delete_account).with(hash_including(action: 'delete_account'))
      worker.perform(delete_args)
    end

    it 'logs error and re-raises when action fails' do
      error = StandardError.new('Service error')
      allow(worker).to receive(:create_account).and_raise(error)

      expect(Rails.logger).to receive(:error).with(/Failed to create_account citadel account for fs account/)
      expect { worker.perform(args) }.to raise_error(StandardError, 'Service error')
    end

    it 'raises NoMethodError for invalid action' do
      invalid_args = { action: 'invalid_action' }
      expect { worker.perform(invalid_args) }.to raise_error(NoMethodError)
    end
  end
end
