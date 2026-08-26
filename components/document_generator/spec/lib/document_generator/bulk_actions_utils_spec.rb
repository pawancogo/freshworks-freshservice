# frozen_string_literal: true

require 'spec_helper'

RSpec.describe DocumentGenerator::BulkActionsUtils, type: :unit do
  describe '.filter_documents' do
    let(:id_a) { Faker::Number.number(digits: 4) }
    let(:id_b) { Faker::Number.number(digits: 4) }
    let(:id_inaccessible) { Faker::Number.number(digits: 5) }

    it 'returns accessible_ids and inaccessible_ids based on permissible scope' do
      account = double('Account')
      scope = double('scope')
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:catalog_requested_documents).and_return(scope)
      allow(scope).to receive(:permissible).with(:view_requested_document).and_return(scope)
      allow(scope).to receive(:where).with(id: [id_a, id_b, id_inaccessible]).and_return(scope)
      allow(scope).to receive(:ids).and_return([id_a, id_b])

      result = described_class.filter_documents([id_a, id_b, id_inaccessible], privilege: :view_requested_document)

      expect(result[:accessible_ids]).to eq([id_a, id_b])
      expect(result[:inaccessible_ids]).to eq([id_inaccessible])
    end

    it 'passes privilege to permissible scope' do
      doc_id = Faker::Number.number(digits: 3)
      account = double('Account')
      scope = double('scope')
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:catalog_requested_documents).and_return(scope)
      allow(scope).to receive(:permissible).with(:delete_requested_document).and_return(scope)
      allow(scope).to receive(:where).with(id: [doc_id]).and_return(scope)
      allow(scope).to receive(:ids).and_return([doc_id])

      result = described_class.filter_documents([doc_id], privilege: :delete_requested_document)

      expect(result[:accessible_ids]).to eq([doc_id])
      expect(result[:inaccessible_ids]).to eq([])
    end

    it 'normalizes document_ids to integers for comparison' do
      doc_id = Faker::Number.number(digits: 3)
      account = double('Account')
      scope = double('scope')
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:catalog_requested_documents).and_return(scope)
      allow(scope).to receive(:permissible).with(:view_requested_document).and_return(scope)
      allow(scope).to receive(:where).with(id: [doc_id.to_s]).and_return(scope)
      allow(scope).to receive(:ids).and_return([doc_id])

      result = described_class.filter_documents([doc_id.to_s], privilege: :view_requested_document)

      expect(result[:accessible_ids]).to eq([doc_id])
      expect(result[:inaccessible_ids]).to eq([])
    end
  end

  describe '.enqueue_destroy_worker' do
    it 'enqueues BulkDestroyWorker with document_ids' do
      document_ids = Array.new(3) { Faker::Number.number(digits: 4) }
      expect(SidekiqWorker).to receive(:enqueue).with(DocumentGenerator::BulkDestroyWorker, document_ids: document_ids)

      described_class.enqueue_destroy_worker(document_ids)
    end
  end

  describe '.enqueue_download_worker' do
    it 'enqueues BulkDownloadWorker with document_ids and returns jid' do
      document_ids = Array.new(2) { Faker::Number.number(digits: 4) }
      jid = Faker::Alphanumeric.alphanumeric(number: 24)
      allow(SidekiqWorker).to receive(:enqueue).with(DocumentGenerator::BulkDownloadWorker, document_ids: document_ids).and_return(jid)

      result = described_class.enqueue_download_worker(document_ids)

      expect(result).to eq(jid)
    end
  end

  describe '.build_destroy_response' do
    let(:id_a) { Faker::Number.number(digits: 4) }
    let(:id_b) { Faker::Number.number(digits: 4) }
    let(:id_c) { Faker::Number.number(digits: 4) }

    it 'returns ok status and success data when no inaccessible ids' do
      filter_result = { accessible_ids: [id_a, id_b], inaccessible_ids: [] }
      response = described_class.build_destroy_response(filter_result)

      expect(response[:status]).to eq(:ok)
      expect(response[:data][:status]).to eq('success')
      expect(response[:data][:total_count]).to eq(2)
      expect(response[:data][:success_count]).to eq(2)
      expect(response[:data][:failed_count]).to eq(0)
      expect(response[:data]).not_to have_key(:errors)
    end

    it 'returns multi_status and success data with errors when some inaccessible ids' do
      filter_result = { accessible_ids: [id_a], inaccessible_ids: [id_b, id_c] }
      response = described_class.build_destroy_response(filter_result)

      expect(response[:status]).to eq(:multi_status)
      expect(response[:data][:status]).to eq('success')
      expect(response[:data][:total_count]).to eq(3)
      expect(response[:data][:success_count]).to eq(1)
      expect(response[:data][:failed_count]).to eq(2)
      expect(response[:data][:errors]).to eq(
        ids: [id_b, id_c],
        code: 'access_denied',
        message: 'You are not authorized to perform this action'
      )
    end

    it 'returns bad_request and failed data when all inaccessible' do
      filter_result = { accessible_ids: [], inaccessible_ids: [id_a, id_b] }
      response = described_class.build_destroy_response(filter_result)

      expect(response[:status]).to eq(:bad_request)
      expect(response[:data][:status]).to eq('failed')
      expect(response[:data][:total_count]).to eq(2)
      expect(response[:data][:success_count]).to eq(0)
      expect(response[:data][:failed_count]).to eq(2)
      expect(response[:data][:errors]).to eq(
        ids: [id_a, id_b],
        code: 'access_denied',
        message: 'You are not authorized to perform this action'
      )
    end
  end

  describe '.build_download_response' do
    it 'returns accepted status and processing data with request_id' do
      jid = Faker::Alphanumeric.alphanumeric(number: 24)
      response = described_class.build_download_response(jid)

      expect(response[:status]).to eq(:accepted)
      expect(response[:data][:status]).to eq('processing')
      expect(response[:data][:message]).to eq('')
      expect(response[:data][:request_id]).to eq(jid)
    end

    it 'accepts nil request_id when no documents to download' do
      response = described_class.build_download_response(nil)

      expect(response[:status]).to eq(:accepted)
      expect(response[:data][:request_id]).to be_nil
    end
  end

  describe '.response_data' do
    it 'returns hash with status, total_count, success_count, failed_count' do
      total = Faker::Number.between(from: 5, to: 20)
      success = total - 2
      failed = 2
      data = described_class.response_data(total, success, failed, 'success')

      expect(data).to eq(status: 'success', total_count: total, success_count: success, failed_count: failed)
    end

    it 'defaults status to success when not passed' do
      count = Faker::Number.between(from: 1, to: 10)
      data = described_class.response_data(count, count, 0)

      expect(data[:status]).to eq('success')
    end
  end
end
