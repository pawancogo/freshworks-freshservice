# frozen_string_literal: true

require 'spec_helper'

::RSpec.describe ::BulkImport::Processors::TicketEntityProcessor, type: :unit do
  let(:job_id) { 'test_job_123' }
  let(:payload_json) { '{"subject":"Test Ticket","description":"Test Description"}' }
  let(:account_id) { 123 }
  let(:args) { { job_id: job_id, payload_json: ::JSON.parse(payload_json), account_id: account_id, bulk_action_name: 'create' } }
  let(:processor) { described_class.new(args) }

  before do
    ::User.first.make_current
  end

  describe '#initialize' do
    it 'sets instance variables from args' do
      expect(processor.instance_variable_get(:@payload_json)).to eq(::JSON.parse(payload_json))
      expect(processor.instance_variable_get(:@account_id)).to eq(account_id)
    end
  end

  describe '#process_entity' do
    it 'returns a hash with dummy id' do
      result = processor.process_entity
      expect(result).to be_a(::Hash)
      expect(result[:id]).to be_nil
    end

    it 'handles empty payload_json' do
      empty_args = args.merge(payload_json: ::JSON.parse('{}'))
      empty_processor = described_class.new(empty_args)
      result = empty_processor.process_entity
      expect(result).to be_a(::Hash)
      expect(result[:id]).to be_nil
    end
  end
end
