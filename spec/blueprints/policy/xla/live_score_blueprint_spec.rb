# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe ::Policy::Xla::LiveScoreBlueprint, type: :unit do
  let(:live_score) do
    OpenStruct.new(
      xla_score: 80,
      xla_score_level: 'EXCELLENT',
      xla_score_calculation_due_by: '2026-01-01T10:30:00Z',
      reliability: { score: 45, max_score: 50, score_level: 'EXCELLENT' },
      quality:     { score: 18, max_score: 25, score_level: 'GOOD' },
      effort:      { score: 19, max_score: 25, score_level: 'EXCELLENT' },
      detailed_parameters:     [{ name: 'First Response', value: '12m' }],
      protips_sub_attributes:  [{ state: 'AT_RISK', tip: 'Assign an agent soon' }]
    )
  end

  def render(view:, options: {})
    JSON.parse(
      described_class.render(live_score, { view: view }.merge(options)),
      symbolize_names: true
    )
  end

  describe 'view :live_score_metrics' do
    it 'emits the core composite score fields' do
      payload = render(view: :live_score_metrics)
      expect(payload[:xla_score]).to eq(80)
      expect(payload[:xla_score_level]).to eq('EXCELLENT')
      expect(payload[:xla_score_calculation_due_by]).to eq('2026-01-01T10:30:00Z')
    end

    it 'emits one block per THEMES entry from XlaConstants' do
      payload = render(view: :live_score_metrics)
      XlaConstants::THEMES.each do |theme|
        expect(payload).to have_key(theme), "expected payload to expose :#{theme}"
        expect(payload[theme]).to include(:score, :max_score, :score_level)
      end
    end

    context 'detailed_view gating (option-driven)' do
      it 'omits detailed_parameters and protips_sub_attributes by default' do
        payload = render(view: :live_score_metrics)
        expect(payload).not_to have_key(:detailed_parameters)
        expect(payload).not_to have_key(:protips_sub_attributes)
      end

      it 'includes detailed_parameters and protips_sub_attributes when detailed_view option is truthy AND the payload carries them' do
        payload = render(view: :live_score_metrics, options: { detailed_view: true })
        expect(payload[:detailed_parameters]).to eq([{ name: 'First Response', value: '12m' }])
        expect(payload[:protips_sub_attributes]).to eq([{ state: 'AT_RISK', tip: 'Assign an agent soon' }])
      end

      it 'omits detailed fields when the option is true but the live_score payload does not carry them' do
        stripped = live_score.dup
        stripped.detailed_parameters    = nil
        stripped.protips_sub_attributes = nil

        payload = JSON.parse(described_class.render(stripped, view: :live_score_metrics, detailed_view: true), symbolize_names: true)

        expect(payload).not_to have_key(:detailed_parameters)
        expect(payload).not_to have_key(:protips_sub_attributes)
      end

      it 'omits detailed fields when the option is explicitly false' do
        payload = render(view: :live_score_metrics, options: { detailed_view: false })
        expect(payload).not_to have_key(:detailed_parameters)
        expect(payload).not_to have_key(:protips_sub_attributes)
      end

      it 'treats detailed_view: nil as not requested' do
        payload = render(view: :live_score_metrics, options: { detailed_view: nil })
        expect(payload).not_to have_key(:detailed_parameters)
        expect(payload).not_to have_key(:protips_sub_attributes)
      end
    end

    context 'when the service returned a nil-per-field payload (stale-fallback safety net)' do
      # A brand new entity with no xla_detail still hits the blueprint; all
      # top-level score fields will be nil and every theme block will be
      # absent (we pass nil for them). The blueprint must render without
      # raising and emit nil fields.
      it 'renders nil for every declared field without raising' do
        empty_struct = OpenStruct.new(
          xla_score: nil, xla_score_level: nil, xla_score_calculation_due_by: nil,
          detailed_parameters: nil, protips_sub_attributes: nil
        )
        XlaConstants::THEMES.each { |t| empty_struct[t] = nil }

        expect do
          payload = JSON.parse(described_class.render(empty_struct, view: :live_score_metrics), symbolize_names: true)
          expect(payload[:xla_score]).to be_nil
          expect(payload[:xla_score_level]).to be_nil
          XlaConstants::THEMES.each { |t| expect(payload).to have_key(t) }
        end.not_to raise_error
      end
    end
  end
end
