# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ::BulkImport::Processors::NoteEntityProcessor, type: :unit do
  let(:payload_json) { { ticket_id: 123, body: "a note body", private: false, user_id: 42, incoming: false } }
  let(:account_id) { 10 }
  let(:user_id) { 42 }
  let(:controller_double) { instance_double(::BulkApiNotesController) }

  before do
    allow(::BulkApiNotesController).to receive(:new).and_return(controller_double)
  end

  describe '#process_entity' do
    it 'delegates to BulkApiNotesController#run_action with correct params' do
      expected_result = { id: 'note-123', errors: nil }

      expect(controller_double).to receive(:run_action)
        .with(payload_json, account_id, user_id, 'create')
        .and_return(expected_result)

      processor = described_class.new(payload_json: payload_json, account_id: account_id, user_id: user_id, bulk_action_name: 'create')
      result = processor.process_entity

      expect(result).to eq(expected_result)
    end
  end
end
