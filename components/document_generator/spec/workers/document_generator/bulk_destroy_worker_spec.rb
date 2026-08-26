# frozen_string_literal: true

require 'spec_helper'
require_relative '../../document_generator_helper'

RSpec.describe DocumentGenerator::BulkDestroyWorker, type: :worker do
  include DocumentGeneratorHelper

  let(:document_ids) { Array.new(2) { Faker::Number.number(digits: 5) } }
  let(:args) { { document_ids: document_ids } }
  let(:account_id) { Faker::Number.number(digits: 5) }
  let(:account) { double('Account', id: account_id) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#perform' do
    it 'tags logger with DOCUMENT-BULK-DESTROY-WORKER and account id' do
      scope = double('scope')
      allow(account).to receive(:catalog_requested_documents).and_return(scope)
      allow(scope).to receive(:permissible).with(:delete_requested_document).and_return(scope)
      allow(scope).to receive(:includes).with(:direct_attachment, :signature_requests, :signature_usage).and_return(scope)
      allow(scope).to receive(:where).with(id: document_ids).and_return([])

      expect(Rails.logger).to receive(:tagged).with('DOCUMENT-BULK-DESTROY-WORKER', account_id).and_yield

      described_class.new.perform(args)
    end

    it 'calls set_current_user with args' do
      scope = double('scope')
      allow(account).to receive(:catalog_requested_documents).and_return(scope)
      allow(scope).to receive(:permissible).with(:delete_requested_document).and_return(scope)
      allow(scope).to receive(:includes).with(:direct_attachment, :signature_requests, :signature_usage).and_return(scope)
      allow(scope).to receive(:where).with(id: document_ids).and_return([])

      worker = described_class.new
      expect(worker).to receive(:set_current_user).with(args)

      worker.perform(args)
    end

    it 'loads permissible documents and destroys each' do
      doc1_id = Faker::Number.number(digits: 4)
      doc2_id = Faker::Number.number(digits: 4)
      doc1 = double('Document', id: doc1_id)
      doc2 = double('Document', id: doc2_id)
      documents = [doc1, doc2]
      scope = double('scope')

      allow(account).to receive(:catalog_requested_documents).and_return(scope)
      allow(scope).to receive(:permissible).with(:delete_requested_document).and_return(scope)
      allow(scope).to receive(:includes).with(:direct_attachment, :signature_requests, :signature_usage).and_return(scope)
      allow(scope).to receive(:where).with(id: document_ids).and_return(documents)
      allow_any_instance_of(described_class).to receive(:set_current_user)

      expect(doc1).to receive(:destroy!)
      expect(doc2).to receive(:destroy!)

      described_class.new.perform(args)
    end

    it 'calls Result::ErrorHandler when destroy! raises StandardError' do
      doc_id = Faker::Number.number(digits: 4)
      doc = double('Document', id: doc_id)
      scope = double('scope')
      error_msg = Faker::Lorem.sentence
      error = StandardError.new(error_msg)

      allow(account).to receive(:catalog_requested_documents).and_return(scope)
      allow(scope).to receive(:permissible).with(:delete_requested_document).and_return(scope)
      allow(scope).to receive(:includes).with(:direct_attachment, :signature_requests, :signature_usage).and_return(scope)
      allow(scope).to receive(:where).with(id: document_ids).and_return([doc])
      allow_any_instance_of(described_class).to receive(:set_current_user)
      allow(doc).to receive(:destroy!).and_raise(error)

      expect(Result::ErrorHandler).to receive(:call).with(
        error,
        context: "Document deletion exception: account_id=#{account_id} document_id=#{doc_id}"
      )

      described_class.new.perform(args)
    end

    it 'continues to next document when one raises' do
      doc1_id = Faker::Number.number(digits: 4)
      doc2_id = Faker::Number.number(digits: 4)
      doc1 = double('Document', id: doc1_id)
      doc2 = double('Document', id: doc2_id)
      scope = double('scope')

      allow(account).to receive(:catalog_requested_documents).and_return(scope)
      allow(scope).to receive(:permissible).with(:delete_requested_document).and_return(scope)
      allow(scope).to receive(:includes).with(:direct_attachment, :signature_requests, :signature_usage).and_return(scope)
      allow(scope).to receive(:where).with(id: document_ids).and_return([doc1, doc2])
      allow_any_instance_of(described_class).to receive(:set_current_user)
      allow(doc1).to receive(:destroy!).and_raise(StandardError.new(Faker::Lorem.sentence))
      allow(Result::ErrorHandler).to receive(:call)

      expect(doc2).to receive(:destroy!)

      described_class.new.perform(args)
    end

    it 'works with string keys in args (where receives id: nil when args use string keys)' do
      scope = double('scope')
      allow(account).to receive(:catalog_requested_documents).and_return(scope)
      allow(scope).to receive(:permissible).with(:delete_requested_document).and_return(scope)
      allow(scope).to receive(:includes).with(:direct_attachment, :signature_requests, :signature_usage).and_return(scope)
      allow(scope).to receive(:where).and_return([])

      expect { described_class.new.perform('document_ids' => document_ids) }.not_to raise_error
    end
  end

  describe 'sidekiq options' do
    it 'uses bulk_actions queue' do
      expect(described_class.sidekiq_options_hash['queue']).to eq(:document_bulk_actions)
    end

    it 'has retry 5' do
      expect(described_class.sidekiq_options_hash['retry']).to eq(5)
    end
  end
end
