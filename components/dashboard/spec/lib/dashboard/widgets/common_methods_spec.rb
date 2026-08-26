# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Dashboard::Widgets::CommonMethods, type: :unit do
  describe '.get_unassigned_label' do
    context 'when group_by is an agent/group-style field' do
      it 'returns the unassigned summary string' do
        # Classification: High Importance
        # Type: Happy Path
        # Scenario: Agent/group buckets use the shared Unassigned label
        # Impact: Dashboard widget filters show correct copy for unassigned agents/groups
        I18n.with_locale(:en) do
          expect(described_class.get_unassigned_label('group_id', 'Category')).to eq(
            I18n.t('helpdesk.dashboard.summary.unassigned')
          )
        end
      end
    end

    context 'when group_by is not agent/group-style' do
      it 'uses unassigned_field_label for English' do
        # Classification: High Importance
        # Type: Happy Path
        # Scenario: Empty field buckets use dedicated interpolated label copy
        # Impact: English dashboard widgets show "No {field}" without reusing plain_no
        I18n.with_locale(:en) do
          expect(described_class.get_unassigned_label('default_category', 'Category')).to eq(
            I18n.t('helpdesk.dashboard.summary.unassigned_field_label', label: 'Category')
          )
        end
      end

      it 'falls back to plain_no for Korean when the locale file has no dedicated key' do
        # Classification: High Importance
        # Type: Edge Case
        # Scenario: ko has plain_no but not unassigned_field_label — must not use English fallback
        # Impact: Korean widgets show 아니요 + field label, not English "No ..."
        I18n.with_locale(:ko) do
          label = 'Category'
          expect(I18n).to receive(:exists?).with(
            'helpdesk.dashboard.summary.unassigned_field_label',
            locale: :ko,
            fallback: false
          ).and_call_original
          expect(described_class.get_unassigned_label('default_category', label)).to eq(
            "#{I18n.t('plain_no')} #{label}"
          )
        end
      end

      it 'uses Norwegian none wording for empty field values' do
        # Classification: High Importance
        # Type: Edge Case
        # Scenario: Norwegian locale provides Ingen wording via translation key
        # Impact: Customers see natural Norwegian (e.g. Ingen kategori) on dashboard widgets
        I18n.with_locale(:'nb-NO') do
          expect(described_class.get_unassigned_label('default_category', 'Kategori')).to eq('Ingen Kategori')
        end
      end
    end
  end
end
