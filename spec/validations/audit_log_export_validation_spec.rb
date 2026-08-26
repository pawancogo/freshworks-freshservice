# frozen_string_literal: true
require 'spec_helper'

RSpec.describe AuditLogExportValidation, type: :controller do
  describe '#filter_type_validation' do
    let(:valid_types) { described_class::SUPPORTED_FILTER_TYPES }
    let(:validation) do
      described_class.new(
        since: '2024-02-01T00:00:00Z',
        before: '2024-01-01T00:00:00Z',
        filters: filters,
        workspace_display_id: 1
      )
    end

    context 'when filters[:type] contains only supported types' do
      let(:filters) { { type: [valid_types.first, valid_types.last] } }

      it 'does not add errors' do
        validation.filter_type_validation
        expect(validation.errors[:filter_type]).to be_empty
      end
    end

    context 'when filters[:type] contains unsupported types' do
      let(:filters) { { type: ['foo', valid_types.first] } }

      it 'adds filter_type_not_supported error' do
        validation.filter_type_validation
        expect(validation.errors[:filter_type]).to include(I18n.t('errors.messages.filter_type_not_supported'))
      end
    end

    context 'when filters[:type] is not present' do
      let(:filters) { { type: [] } }

      it 'does not add errors' do
        validation.filter_type_validation
        expect(validation.errors[:filter_type]).to be_empty
      end
    end
  end
end
