# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Policy::Xla::LiveScoreService, type: :unit do
  # --- Test doubles ------------------------------------------------------

  # xla_detail mirrors just the public surface that the service touches.
  let(:xla_detail) do
    OpenStruct.new(
      xla_recal_due_by: Time.utc(2026, 1, 1, 10, 30, 0),
      meta: stale_meta,
      xla_score: 42,
      reliability_score: 40,
      quality_score: 50,
      effort_score: 60,
      xla_score_level: XlaConstants::SCORE_LEVEL_ENUM[:average],
      reliability_score_level: XlaConstants::SCORE_LEVEL_ENUM[:average],
      quality_score_level: XlaConstants::SCORE_LEVEL_ENUM[:good],
      effort_score_level: XlaConstants::SCORE_LEVEL_ENUM[:excellent]
    )
  end

  let(:stale_meta) do
    { theme_weightages: { reliability: 40, quality: 30, effort: 30 } }
  end

  let(:policy_action_data) do
    {
      theme_weightages: { reliability: 50, quality: 25, effort: 25 },
      conditions: {
        reliability: {
          due_by: {
            any: [
              {
                field_type: 'resolution_time_bhrs',
                operator: 'greater_than',
                value: 100,
                score: -10,
                evaluate_on: 'ticket'
              }
            ]
          }
        }
      }
    }
  end

  let(:fresh_meta) do
    {
      theme_weightages: { reliability: 50, quality: 25, effort: 25 },
      metrics: {
        due_by: {
          matched_rule: nil,
          current_value: 98,
          deduction: false,
          reward: false
        }
      },
      protips_display_overrides: {}
    }
  end

  let(:fresh_score_hash) do
    {
      xla_score: 80,
      reliability_score: 90,
      quality_score: 70,
      effort_score: 75,
      xla_score_level: XlaConstants::SCORE_LEVEL_ENUM[:excellent],
      reliability_score_level: XlaConstants::SCORE_LEVEL_ENUM[:excellent],
      quality_score_level: XlaConstants::SCORE_LEVEL_ENUM[:good],
      effort_score_level: XlaConstants::SCORE_LEVEL_ENUM[:excellent],
      meta: fresh_meta
    }
  end

  let(:cached_policy_details) { { active: true, action_data: policy_action_data } }

  # The real concern delegates xla_score / *_score_level to xla_detail.
  # Re-create that delegation on the double so the service's stale path
  # (which calls `entity.send(field)`) works without coupling to AR.
  let(:entity) do
    d = double(
      'Entity',
      id: 1,
      class: Class.new { def self.name = 'Helpdesk::Ticket' },
      xla_detail: xla_detail,
      compute_xla_score: fresh_score_hash,
      cached_xla_policy_details: cached_policy_details,
      xla_policy_config: xla_policy_config
    )
    (XlaConstants::XLA_SCORE_KEYS + XlaConstants::XLA_SCORE_LEVEL_KEYS).each do |field|
      allow(d).to receive(field) { xla_detail.public_send(field) }
    end
    d
  end

  let(:xla_policy_config) do
    Module.new do
      module_function

      def should_compute_score?(_entity) = true
    end
  end

  subject(:service) { described_class.new(entity) }

  # --- Specs -------------------------------------------------------------

  describe '#call' do
    context 'when the entity has no xla_detail' do
      it 'returns an empty hash (nothing to render)' do
        allow(entity).to receive(:xla_detail).and_return(nil)
        expect(service.call).to eq({})
      end
    end

    context 'fresh-compute path (entity.compute_xla_score returns a hash)' do
      it 'surfaces the composite xla_score from the fresh result' do
        result = service.call
        expect(result.xla_score).to eq(80)
      end

      it 'maps xla_score_level enum -> upper-case label string' do
        expect(service.call.xla_score_level).to eq('EXCELLENT')
      end

      it 'ISO-8601-encodes xla_score_calculation_due_by from xla_detail in UTC' do
        expect(service.call.xla_score_calculation_due_by).to eq('2026-01-01T10:30:00Z')
      end

      it 'sets xla_score_calculation_due_by to nil when xla_recal_due_by is nil (safe navigation)' do
        allow(xla_detail).to receive(:xla_recal_due_by).and_return(nil)
        expect(service.call.xla_score_calculation_due_by).to be_nil
      end

      it 'normalizes xla_recal_due_by to UTC before ISO-8601 when the timestamp has an offset' do
        allow(xla_detail).to receive(:xla_recal_due_by).and_return(Time.new(2026, 1, 1, 5, 0, 0, '+05:00'))
        expect(service.call.xla_score_calculation_due_by).to eq('2026-01-01T00:00:00Z')
      end

      it 'emits weighted theme blocks computed from the meta.theme_weightages' do
        result = service.call
        # reliability: 90 * 50/100 = 45, quality: 70 * 25/100 ~ 18, effort: 75 * 25/100 ~ 19
        expect(result.reliability).to eq(score: 45, max_score: 50, score_level: 'EXCELLENT')
        expect(result.quality).to eq(score: 18, max_score: 25, score_level: 'GOOD')
        expect(result.effort).to eq(score: 19, max_score: 25, score_level: 'EXCELLENT')
      end

      # theme_weightages always lists every theme with a numeric weight; use 0 to omit a block.
      it 'omits theme blocks when that theme_weightages weight is zero' do
        custom_meta = { theme_weightages: { reliability: 100, quality: 0, effort: 0 } }
        allow(entity).to receive(:compute_xla_score).and_return(
          fresh_score_hash.merge(meta: custom_meta)
        )
        result = service.call
        expect(result.to_h).to include(:reliability)
        expect(result.to_h).not_to include(:quality, :effort)
      end

      it 'omits one theme when its weight is zero and keeps the others' do
        custom_meta = { theme_weightages: { reliability: 50, quality: 0, effort: 25 } }
        allow(entity).to receive(:compute_xla_score).and_return(
          fresh_score_hash.merge(meta: custom_meta)
        )
        result = service.call
        expect(result.to_h).to include(:reliability, :effort)
        expect(result.to_h).not_to include(:quality)
      end

      it 'leaves detailed_parameters and protips_sub_attributes nil when detailed_view is false' do
        result = service.call
        expect(result.detailed_parameters).to be_nil
        expect(result.protips_sub_attributes).to be_nil
      end

      it 'merges pro-tips payload when detailed_view is true and meta + policy are renderable' do
        result = described_class.new(entity, detailed_view: true).call
        expect(result.detailed_parameters).to be_an(Array)
        expect(result.detailed_parameters.size).to eq(1)
        expect(result.detailed_parameters.first).to include(
          attribute: 'reliability',
          sub_attribute: 'due_by'
        )
        expect(result.protips_sub_attributes).to be_an(Array)
      end

      it 'passes entity_active from xla_policy_config.should_compute_score? into ProTipsComputationService' do
        allow(xla_policy_config).to receive(:should_compute_score?).and_return(false)
        expect(::XlaScore::ProTipsComputationService).to receive(:new).with(
          hash_including(entity_active: false)
        ).and_call_original

        described_class.new(entity, detailed_view: true).call
      end

      it 'skips the detailed slice when the bound policy is not renderable' do
        allow(entity).to receive(:cached_xla_policy_details).and_return({ active: false, action_data: policy_action_data })
        result = described_class.new(entity, detailed_view: true).call
        expect(result.detailed_parameters).to be_nil
        expect(result.protips_sub_attributes).to be_nil
      end

      it 'skips the detailed slice when meta is blank even if detailed_view is true' do
        allow(entity).to receive(:compute_xla_score).and_return(fresh_score_hash.merge(meta: {}))
        result = described_class.new(entity, detailed_view: true).call
        expect(result.detailed_parameters).to be_nil
        expect(result.protips_sub_attributes).to be_nil
      end
    end

    context 'stale-fallback path (compute_xla_score returns nil)' do
      before do
        allow(entity).to receive(:compute_xla_score).and_return(nil)
      end

      it 'falls back to persisted xla_detail fields' do
        result = service.call
        expect(result.xla_score).to eq(42)
        expect(result.xla_score_level).to eq('AVERAGE')
      end

      it 'uses the persisted meta.theme_weightages for theme blocks' do
        result = service.call
        # reliability_score 40 * weight 40 / 100 = 16
        expect(result.reliability[:score]).to eq(16)
        expect(result.reliability[:max_score]).to eq(40)
      end

      it 'tolerates an xla_detail with a nil meta (no theme blocks, only top-level score fields)' do
        allow(xla_detail).to receive(:meta).and_return(nil)
        result = service.call
        expect(result.xla_score).to eq(42)
        expect(result.to_h.keys).not_to include(:reliability, :quality, :effort)
      end
    end

    context 'when anything inside the pipeline raises' do
      it 'rescues StandardError, logs, and returns {}' do
        allow(entity).to receive(:compute_xla_score).and_raise(StandardError, 'boom')
        expect(Rails.logger).to receive(:error).with(/\[Xla\] LiveScoreService failed.*boom/)
        expect(service.call).to eq({})
      end
    end
  end

  describe '#scale (private helper via theme blocks)' do
    it 'treats blank raw scores as 0' do
      allow(entity).to receive(:compute_xla_score).and_return(
        fresh_score_hash.merge(reliability_score: nil)
      )
      expect(service.call.reliability[:score]).to eq(0)
    end

    it 'rounds to the nearest integer' do
      # 33 * 25/100 = 8.25 -> 8
      allow(entity).to receive(:compute_xla_score).and_return(
        fresh_score_hash.merge(
          reliability_score: 33,
          meta: { theme_weightages: { reliability: 25, quality: 0, effort: 0 } }
        )
      )
      expect(service.call.reliability[:score]).to eq(8)
    end
  end

  describe 'detailed_view argument' do
    it 'adds detailed_parameters and protips_sub_attributes only when detailed_view is true' do
      plain    = described_class.new(entity).call
      detailed = described_class.new(entity, detailed_view: true).call

      expect(plain.detailed_parameters).to be_nil
      expect(plain.protips_sub_attributes).to be_nil
      expect(detailed.detailed_parameters).not_to be_nil
      expect(detailed.detailed_parameters).not_to be_empty
      expect(detailed.protips_sub_attributes).not_to be_nil
    end
  end
end
