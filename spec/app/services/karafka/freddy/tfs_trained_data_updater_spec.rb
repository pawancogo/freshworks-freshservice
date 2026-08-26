# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::Freddy::TfsTrainedDataUpdater, type: :service do
  let(:payload_status) { ::Freddy::CopilotConstants::TFS_TRAINING_PAYLOAD_STATUS }
  let(:tfs_config) do
    {
      enabled: true,
      fields: %w[priority],
      eligible_fields: %w[priority],
      threshold: 'high',
      trained_data: nil
    }
  end
  let(:field) { 'priority' }
  let(:status) { payload_status[:success] }

  subject(:updater) { described_class.new(tfs_config: tfs_config, field: field, status: status) }

  describe '#call' do
    it 'returns false when tfs_config is blank' do
      expect(Config).not_to receive(:ml_tfs=)

      blank_updater = described_class.new(tfs_config: nil, field: field, status: status)
      expect(blank_updater.call).to eq(false)
    end

    it 'returns false when status is blank' do
      expect(Config).not_to receive(:ml_tfs=)

      blank_status_updater = described_class.new(tfs_config: tfs_config, field: field, status: nil)
      expect(blank_status_updater.call).to eq(false)
    end

    it 'persists trained_data and returns true when config and status are present' do
      expect(Config).to receive(:ml_tfs=) do |merged|
        expect(merged[:trained_data]).to include(
          hash_including('name' => 'priority', 'model_trained' => true, 'training_issue' => nil)
        )
      end

      expect(updater.call).to eq(true)
    end

    it 'raises ArgumentError for an unknown status' do
      invalid = described_class.new(tfs_config: tfs_config, field: field, status: 'UNKNOWN')

      expect { invalid.call }.to raise_error(ArgumentError, /Invalid training status/)
    end

    it 'saves the locked config row when config_record is provided' do
      config_record = instance_double(Config)
      allow(config_record).to receive(:config=)
      expect(config_record).to receive(:save!)

      locked_updater = described_class.new(
        tfs_config: tfs_config,
        field: field,
        status: status,
        config_record: config_record
      )
      expect(Config).not_to receive(:ml_tfs=)
      expect(locked_updater.call).to eq(true)
    end
  end
end
