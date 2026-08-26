# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::CopilotConstants, type: :unit do
  describe 'TFS unification constants' do
    it 'defines TFS field payload types, model, and default fields' do
      expect(described_class::TFS_FIELD_PAYLOAD_TYPES[:create]).to eq('fs_tfs_field_create')
      expect(described_class::TFS_FIELD_PAYLOAD_TYPES[:update]).to eq('fs_tfs_field_update')
      expect(described_class::TFS_FIELD_PAYLOAD_TYPES[:destroy]).to eq('fs_tfs_field_destroy')
      expect(described_class::TFS_MODEL).to eq('Account::TFS')
      expect(described_class::TFS_DEFAULT_FIELD_NAMES).to eq(%i[group category urgency priority impact])
      expect(described_class::TFS_DEFAULT_THRESHOLD).to eq('high')
    end
  end

  describe 'TFS training status (Kafka)' do
    it 'defines payload status strings' do
      expect(described_class::TFS_TRAINING_PAYLOAD_STATUS[:success]).to eq('SUCCESS')
      expect(described_class::TFS_TRAINING_PAYLOAD_STATUS[:insufficient_data]).to eq('INSUFFICIENT_DATA')
      expect(described_class::TFS_TRAINING_PAYLOAD_STATUS[:partially_insufficient_data]).to eq('PARTIALLY_INSUFFICIENT_DATA')
    end

    it 'maps ticket_field_model_training_status to TfsTrainingStatusService' do
      expect(described_class::EVENT_SERVICE_MAP['ticket_field_model_training_status']).to eq('TfsTrainingStatusService')
      expect(described_class::EVENT_PAYLOAD_TYPES).to include('ticket_field_model_training_status')
    end
  end
end
