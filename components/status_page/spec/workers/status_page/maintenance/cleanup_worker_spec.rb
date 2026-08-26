# frozen_string_literal: true

require_relative '../../../spec_helper'

describe StatusPage::Maintenance::CleanupWorker, type: :worker do
  let(:status_page_id) { Faker::Number.number(digits: 8).to_i }

  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :status_page_cleanup }
    it { is_expected.to be_retryable 3 }
  end

  describe '#enqueue' do
    it 'should enqueue worker and increase job size' do
      expect { described_class.enqueue(status_page_id: status_page_id) }.to change(described_class.jobs, :size).by(1)
    end

    it 'should enqueue worker with nil status_page_id' do
      expect { described_class.enqueue(status_page_id: nil) }.to change(described_class.jobs, :size).by(1)
    end
  end

  describe '#perform' do
    it 'should call maintenance mappings cleanup service with nil status_page_id' do
      expect(StatusPage::Maintenance::CleanupService).to receive(:call).with(status_page_id: nil)
      subject.perform(status_page_id: nil)
    end

    it 'should call maintenance mappings cleanup service with valid status_page_id' do
      expect(StatusPage::Maintenance::CleanupService).to receive(:call).with(status_page_id: status_page_id)
      subject.perform(status_page_id: status_page_id)
    end

    it 'should call maintenance mappings cleanup service when args is a hash' do
      args = { status_page_id: status_page_id }
      expect(StatusPage::Maintenance::CleanupService).to receive(:call).with(status_page_id: status_page_id)
      subject.perform(args)
    end
  end
end
