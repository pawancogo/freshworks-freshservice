# frozen_string_literal: true

require "#{ROOT}/lib/bulk_processing/progress_tracker"

RSpec.describe BulkProcessing::ProgressTracker, type: :unit do
  let(:progress_flag) { 'test_progress_flag' }
  let(:start_id) { 0 }
  let(:mock_base_redis) { double('BaseRedis') }

  subject { described_class.new(progress_flag: progress_flag, start_id: start_id) }

  before do
    allow(mock_base_redis).to receive(:set_key)
    allow(mock_base_redis).to receive(:del)
    stub_const('BaseRedis', mock_base_redis)
  end

  describe '#initialize' do
    it 'sets progress_flag and start_id' do
      expect(subject.progress_flag).to eq(progress_flag)
      expect(subject.start_id).to eq(start_id)
    end

    it 'works with default values' do
      tracker = described_class.new
      expect(tracker.progress_flag).to be_nil
      expect(tracker.start_id).to be_nil
    end
  end

  describe '#track_progress' do
    it 'sets progress flag when start_id is zero and progress_flag is present' do
      expect(mock_base_redis).to receive(:set_key).with(progress_flag, true)
      subject.track_progress
    end

    it 'does not set progress flag when start_id is not zero' do
      tracker = described_class.new(progress_flag: progress_flag, start_id: 100)
      expect(mock_base_redis).not_to receive(:set_key)
      tracker.track_progress
    end

    it 'does not set progress flag when progress_flag is nil' do
      tracker = described_class.new(progress_flag: nil, start_id: 0)
      expect(mock_base_redis).not_to receive(:set_key)
      tracker.track_progress
    end
  end

  describe '#complete_progress' do
    it 'deletes progress flag when present' do
      expect(mock_base_redis).to receive(:del).with(progress_flag)
      subject.complete_progress
    end

    it 'does not delete when progress_flag is nil' do
      tracker = described_class.new(progress_flag: nil, start_id: 0)
      expect(mock_base_redis).not_to receive(:del)
      tracker.complete_progress
    end
  end
end
