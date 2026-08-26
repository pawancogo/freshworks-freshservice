# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::StructuredLogger do
  describe '.log' do
    let(:current_account) { double('Account', id: 123) }
    let(:karafka_uuid) { 'some-uuid' }
    let(:start_time) { Time.now.utc - 10 }  # Simulate start time 10 seconds ago
    let(:job_id) { 'some-job-id' }
    let(:payload_type) { 'some-payload-type' }
    let(:partition) { 0 }
    let(:offset) { 10 }

    before do
      # Mock Account.current
      allow(Account).to receive(:current).and_return(current_account)

      # Mock Current::Karafka values
      allow(Current::Karafka).to receive(:uuid).and_return(karafka_uuid)
      allow(Current::Karafka).to receive(:start_time).and_return(start_time)
      allow(Current::Karafka).to receive(:payload_type).and_return(payload_type)
      allow(Current::Karafka).to receive(:partition).and_return(partition)
      allow(Current::Karafka).to receive(:offset).and_return(offset)
      allow(Current::Karafka).to receive(:job_id).and_return(job_id)

      # Mock DateHelper to convert time to milliseconds
      allow(DateHelper).to receive(:convert_to_milliseconds).and_call_original  # Calls the actual method
    end

    it 'logs successful consumption' do
      expect(FsLogger).to receive(:karafka)
      described_class.log(pass: 1)
    end

    it 'logs failed consumption' do
      expect(FsLogger).to receive(:karafka)
      described_class.log(pass: 0)  # Call the log method with pass=0 (failed)
    end

    it 'handles missing start_time in Current::Karafka' do
      allow(Current::Karafka).to receive(:start_time).and_return(nil)  # Simulate no start_time

      expect(FsLogger).to receive(:karafka)

      described_class.log(pass: 1)  # Call the log method with pass=1
    end
  end
end
