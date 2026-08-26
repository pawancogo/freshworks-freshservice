# frozen_string_literal: true

require 'rails_helper'
require 'karafka/time_tracking/sync_service_factory'

RSpec.describe Karafka::TimeTracking::SyncServiceFactory do
  describe '.build' do
    let(:event) { 'time_entry.updated' }
    let(:payload) { { 'id' => 1, 'data' => 'value' } }

    it 'calls TimeEntryService with correct parameters' do
      expect(Karafka::TimeTracking::TimeEntryService).to receive(:new).with(event: event, payload: payload)
      described_class.build(event: event, payload: payload)
    end
  end
end
