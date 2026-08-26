# frozen_string_literal: true

require 'spec_helper'
require_relative '../../document_generator_helper'

RSpec.describe DocumentGenerator::BulkDownloadWorker, type: :worker do
  include DocumentGeneratorHelper

  let(:document_ids) { Array.new(2) { Faker::Number.number(digits: 5) } }
  let(:args) { { document_ids: document_ids } }
  let(:account_id) { Faker::Number.number(digits: 5) }
  let(:account) { double('Account', id: account_id) }
  let(:jid) { Faker::Alphanumeric.alphanumeric(number: 24) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow_any_instance_of(described_class).to receive(:jid).and_return(jid)
  end

  describe '#perform' do
    it 'tags logger with DOCUMENT-BULK-DOWNLOAD-WORKER and account id' do
      allow_any_instance_of(described_class).to receive(:set_current_user)
      allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
      allow(DocumentGenerator::Services::BulkDownloadService).to receive(:call).and_return(Result.success)

      expect(Rails.logger).to receive(:tagged).with('DOCUMENT-BULK-DOWNLOAD-WORKER', account_id).and_yield

      described_class.new.perform(args)
    end

    it 'calls set_current_user with args' do
      allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
      allow(DocumentGenerator::Services::BulkDownloadService).to receive(:call).and_return(Result.success)

      worker = described_class.new
      expect(worker).to receive(:set_current_user).with(args)

      worker.perform(args)
    end

    it 'calls Helpdesk::Utils::LocaleMethods.set_locale' do
      allow_any_instance_of(described_class).to receive(:set_current_user)
      allow(DocumentGenerator::Services::BulkDownloadService).to receive(:call).and_return(Result.success)

      expect(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)

      described_class.new.perform(args)
    end

    it 'calls BulkDownloadService with document_ids and job_id (jid)' do
      allow_any_instance_of(described_class).to receive(:set_current_user)
      allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)

      expect(DocumentGenerator::Services::BulkDownloadService).to receive(:call).with(
        document_ids: document_ids,
        job_id: jid
      ).and_return(Result.success)

      described_class.new.perform(args)
    end

    it 'completes without error when args have string keys (Sidekiq serialization)' do
      allow_any_instance_of(described_class).to receive(:set_current_user)
      allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
      allow(DocumentGenerator::Services::BulkDownloadService).to receive(:call).and_return(Result.success)

      expect { described_class.new.perform('document_ids' => document_ids) }.not_to raise_error
      expect(DocumentGenerator::Services::BulkDownloadService).to have_received(:call)
    end
  end

  describe 'sidekiq options' do
    it 'uses bulk_actions queue' do
      expect(described_class.sidekiq_options_hash['queue']).to eq(:document_bulk_actions)
    end

    it 'has retry 1' do
      expect(described_class.sidekiq_options_hash['retry']).to eq(1)
    end
  end
end
