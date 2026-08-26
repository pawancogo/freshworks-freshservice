# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe ::XlaScore::XlaScoreComputationService, type: :unit do
  subject(:service) { described_class.new(entity_metrics_hash: metrics, action_data: action_data) }

  # The service short-circuits when entity_metrics_hash is blank?; keep a benign
  # non-empty hash so theme scoring runs unless a context overrides `metrics`.
  let(:metrics) { { xla_spec_metrics_present: true } }
  let(:action_data) { nil }

  before do
    allow(::Config).to receive(:get_object).with(:xla).and_return(nil)
  end

  # Helpers that mirror the canonical (normalized) action_data shape that
  # Policy::Policies::Ticket::XlaActionDataNormalizer writes to the DB:
  # each metric has a single :any array pre-sorted severity-first then
  # generosity-first.
  def build_action_data(weightages:, conditions: {})
    HashWithIndifferentAccess.new(
      theme_weightages: weightages,
      conditions: conditions
    )
  end

  def rule(field:, operator:, value:, score:, unit: nil, evaluate_on: 'ticket')
    r = { operator: operator, field_type: field, evaluate_on: evaluate_on, value: value, score: score }
    r[:unit] = unit if unit
    r
  end

  describe '#call' do
    context 'when action_data is blank' do
      it 'returns nil for nil action_data' do
        expect(described_class.new(entity_metrics_hash: {}, action_data: nil).call).to be_nil
      end

      it 'returns nil for empty hash action_data' do
        expect(described_class.new(entity_metrics_hash: {}, action_data: {}).call).to be_nil
      end
    end

    # NOTE: Upstream validators (Policy::Policies::Ticket::XlaPolicy::
    # StructuralValidations) guarantee:
    #   * theme_weightages sums to exactly 100 (so total_weight is always
    #     positive -- the "all weights zero" input cannot reach this service).
    #   * Any theme with positive weight carries a non-empty conditions hash
    #     with at least one metric rule (so score_theme does not re-guard
    #     blank/empty metric_blocks).
    # Those invalid shapes are a concern for the validator, not this service.

    context 'first-match-wins semantics (the core correctness guarantee)' do
      let(:metrics) { { resolution_time_bhrs: 300 } }
      let(:action_data) do
        build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: {
              due_by: {
                any: [
                  rule(field: 'resolution_time_bhrs', operator: 'equals', value: 300, score: -30),
                  rule(field: 'resolution_time_bhrs', operator: 'greater_than_or_equal', value: 200, score: -20),
                  rule(field: 'resolution_time_bhrs', operator: 'greater_than', value: 100, score: -10)
                ]
              }
            }
          }
        )
      end

      it 'applies only the FIRST matching rule and ignores later matches' do
        # All three rules match 300%, but sum-all would be -60 and we want -30.
        result = service.call
        expect(result[:reliability_score]).to eq(70) # 100 - 30, not 100 - 60
      end
    end

    context 'operator aliasing' do
      let(:metrics) { { resolution_time_bhrs: 200 } }

      it 'aliases "equals" to "is"' do
        data = build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: {
              due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'equals', value: 200, score: -40)] }
            }
          }
        )
        result = described_class.new(entity_metrics_hash: metrics, action_data: data).call
        expect(result[:reliability_score]).to eq(60)
      end

      it 'aliases "not_equals" to "is_not"' do
        data = build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: {
              due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'not_equals', value: 500, score: -40)] }
            }
          }
        )
        result = described_class.new(entity_metrics_hash: metrics, action_data: data).call
        expect(result[:reliability_score]).to eq(60)
      end

      it 'aliases "lesser_than" to "less_than"' do
        data = build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: {
              due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'lesser_than', value: 500, score: 20)] }
            }
          }
        )
        result = described_class.new(entity_metrics_hash: metrics, action_data: data).call
        # raw adjustment +20 is clamped to 100 (SCORE_RANGE max)
        expect(result[:reliability_score]).to eq(100)
      end

      it 'aliases "lesser_than_or_equal" to "less_than_or_eql"' do
        data = build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: {
              due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'lesser_than_or_equal', value: 200, score: 15)] }
            }
          }
        )
        result = described_class.new(entity_metrics_hash: metrics, action_data: data).call
        # raw reward +15 is clamped to 100 (SCORE_RANGE max)
        expect(result[:reliability_score]).to eq(100)
      end

      it 'aliases "greater_than_or_equal" to "greater_than_or_eql"' do
        data = build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: {
              due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'greater_than_or_equal', value: 150, score: -25)] }
            }
          }
        )
        result = described_class.new(entity_metrics_hash: metrics, action_data: data).call
        expect(result[:reliability_score]).to eq(75) # 100 - 25
      end
    end

    context 'unit conversion via ActiveSupport::Duration' do
      let(:action_data) do
        build_action_data(
          weightages: { reliability: 0, quality: 100, effort: 0 },
          conditions: {
            quality: {
              avg_agent_response_time: {
                any: [rule(field: 'avg_agent_response_time', operator: 'greater_than_or_equal', value: 1, unit: unit, score: -30)]
              }
            }
          }
        )
      end

      # avg_agent_response_time metric is in SECONDS; rule value gets converted to seconds via unit.

      context 'minutes' do
        let(:unit) { 'minutes' }
        let(:metrics) { { avg_agent_response_time: 60 } } # exactly 1 minute

        it 'converts 1 minute rule to 60 seconds and matches the metric' do
          result = service.call
          expect(result[:quality_score]).to eq(70)
        end
      end

      context 'hours' do
        let(:unit) { 'hours' }
        let(:metrics) { { avg_agent_response_time: 3_600 } } # exactly 1 hour

        it 'converts 1 hour rule to 3600 seconds' do
          result = service.call
          expect(result[:quality_score]).to eq(70)
        end
      end

      context 'days' do
        let(:unit) { 'days' }
        let(:metrics) { { avg_agent_response_time: 86_400 } }

        it 'converts 1 day rule to 86400 seconds' do
          result = service.call
          expect(result[:quality_score]).to eq(70)
        end
      end

      context 'weeks' do
        let(:unit) { 'weeks' }
        let(:metrics) { { avg_agent_response_time: 604_800 } }

        it 'converts 1 week rule to 604800 seconds' do
          result = service.call
          expect(result[:quality_score]).to eq(70)
        end
      end

      context 'months' do
        let(:unit) { 'months' }
        let(:metrics) { { avg_agent_response_time: 1.month.to_i } }

        it 'converts 1 month rule to seconds using ActiveSupport::Duration (Integer-only)' do
          result = service.call
          expect(result[:quality_score]).to eq(70)
        end
      end

      context 'unknown unit (e.g. "boolean")' do
        let(:unit) { 'boolean' }
        let(:metrics) { { avg_agent_response_time: 1 } }

        it 'passes the value through without conversion' do
          result = service.call
          expect(result[:quality_score]).to eq(70) # 1 >= 1 still matches
        end
      end

      context 'missing unit' do
        let(:metrics) { { avg_agent_response_time: 50 } }
        let(:action_data) do
          build_action_data(
            weightages: { reliability: 0, quality: 100, effort: 0 },
            conditions: {
              quality: {
                avg_agent_response_time: {
                  any: [rule(field: 'avg_agent_response_time', operator: 'greater_than_or_equal', value: 50, score: -30)]
                }
              }
            }
          )
        end

        it 'treats value as raw (unit-less metrics like percentages/counts)' do
          result = service.call
          expect(result[:quality_score]).to eq(70)
        end
      end
    end

    context 'weighted composite score' do
      let(:metrics) { { resolution_time_bhrs: 300, reopen_count: 2 } }
      let(:action_data) do
        build_action_data(
          weightages: { reliability: 20, quality: 40, effort: 40 },
          conditions: {
            reliability: {
              due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'equals', value: 300, score: -50)] }
            },
            quality: {
              reopen_rate: { any: [rule(field: 'reopen_count', operator: 'equals', value: 2, score: -10)] }
            }
            # effort has no matching metrics -> stays at DEFAULT
          }
        )
      end

      it 'persists raw 0..100 theme scores and a weight-averaged composite' do
        result = service.call

        expect(result[:reliability_score]).to eq(50)  # 100 - 50
        expect(result[:quality_score]).to eq(90)      # 100 - 10
        expect(result[:effort_score]).to eq(100)      # no rules -> DEFAULT_THEME_SCORE

        # composite = (50*20 + 90*40 + 100*40) / (20+40+40) = (1000 + 3600 + 4000)/100 = 86
        expect(result[:xla_score]).to eq(86)
      end

      it 'maps band levels from the raw (persisted) theme score' do
        result = service.call

        # raw 50 => :average (1), raw 90 => :excellent (3), raw 100 => :excellent (3)
        expect(result[:reliability_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:average])
        expect(result[:quality_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:excellent])
        expect(result[:effort_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:excellent])
      end
    end

    context 'user-documented scenario: 60/40/0 weights with +10 reward and -20 deduction' do
      # Worked example from the XLA policy spec:
      #   - Reliability reward: resolution_time < 0.5x SLA target => +10 (clamped at 100)
      #   - Quality deduction: public reassignment >= 1 time => -20
      #   - Effort theme has no weight (nil score + nil level)
      # Persisted theme scores (raw 0..100): reliability=100, quality=80, effort=nil
      # Composite XLA score: 92
      let(:metrics) { { resolution_time_bhrs: 40, public_reassignment_count: 1 } }
      let(:action_data) do
        build_action_data(
          weightages: { reliability: 60, quality: 40, effort: 0 },
          conditions: {
            reliability: {
              due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'lesser_than', value: 50, score: 10)] }
            },
            quality: {
              public_reassignment_rate: {
                any: [rule(field: 'public_reassignment_count', operator: 'greater_than_or_equal', value: 1, score: -20)]
              }
            }
          }
        )
      end

      it 'persists raw theme scores with nil for the zero-weight theme and a composite of 92' do
        result = service.call

        # raw reliability = clamp(100 + 10) = 100
        # raw quality     = clamp(100 - 20) = 80
        # effort weight 0 => nil (not scored)
        expect(result[:reliability_score]).to eq(100)
        expect(result[:quality_score]).to eq(80)
        expect(result[:effort_score]).to be_nil

        # composite = (100*60 + 80*40 + 0*0) / (60+40+0) = 9200 / 100 = 92
        expect(result[:xla_score]).to eq(92)
      end

      it 'nil theme score means nil band level; non-nil themes map from their raw score' do
        result = service.call

        # raw 100 => :excellent, raw 80 => :excellent, nil => nil
        expect(result[:reliability_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:excellent])
        expect(result[:quality_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:excellent])
        expect(result[:effort_score_level]).to be_nil
        expect(result[:xla_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:excellent])
      end

      it 'records which metric matched a deduction vs. a reward in :meta, along with the matched rule' do
        result = service.call

        metrics_meta = result[:meta][:metrics]

        # reliability.due_by matched a reward rule (+10) -- flags + matched rule hash
        expect(metrics_meta[:due_by]).to include(deduction: false, reward: true)
        expect(metrics_meta[:due_by][:matched_rule]).to include(
          field_type: 'resolution_time_bhrs', operator: 'lesser_than', value: 50, score: 10
        )

        # quality.public_reassignment_rate matched a deduction rule (-20)
        expect(metrics_meta[:public_reassignment_rate]).to include(deduction: true, reward: false)
        expect(metrics_meta[:public_reassignment_rate][:matched_rule]).to include(
          field_type: 'public_reassignment_count', operator: 'greater_than_or_equal', value: 1, score: -20
        )

        # every metric also captures the current_value it was evaluated against
        # (resolution_time_bhrs=40 and public_reassignment_count=1 from the fixture)
        expect(metrics_meta[:due_by]).to include(current_value: 40)
        expect(metrics_meta[:public_reassignment_rate]).to include(current_value: 1)

        # effort theme carried no rules (weight 0), so no effort metrics appear
        expect(metrics_meta.keys).to contain_exactly(:due_by, :public_reassignment_rate)

        # theme_weightages are persisted alongside metrics so stale-read
        # callers (live score API with policy deleted) can still render
        # per-theme max_score.
        expect(result[:meta][:theme_weightages]).to include(reliability: 60, quality: 40, effort: 0)
      end
    end

    context 'clamping' do
      let(:metrics) { { resolution_time_bhrs: 1000 } }
      let(:action_data) do
        build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: {
              due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'greater_than_or_equal', value: 100, score: -999)] }
            }
          }
        )
      end

      it 'clamps theme score to MIN (0)' do
        expect(service.call[:reliability_score]).to eq(0)
      end

      it 'clamps composite score to MIN (0)' do
        expect(service.call[:xla_score]).to eq(0)
      end
    end

    context 'multiple metrics in one theme' do
      let(:metrics) do
        { reopen_count: 5, public_reassignment_count: 3, avg_agent_response_time: 100 }
      end
      let(:action_data) do
        build_action_data(
          weightages: { reliability: 0, quality: 100, effort: 0 },
          conditions: {
            quality: {
              reopen_rate: {
                any: [rule(field: 'reopen_count', operator: 'equals', value: 5, score: -10)]
              },
              public_reassignment_rate: {
                any: [rule(field: 'public_reassignment_count', operator: 'equals', value: 3, score: -15)]
              },
              avg_agent_response_time: {
                any: [rule(field: 'avg_agent_response_time', operator: 'equals', value: 100, score: -5)]
              }
            }
          }
        )
      end

      it 'sums per-metric first-match scores within a theme' do
        result = service.call
        expect(result[:quality_score]).to eq(70) # 100 - 10 - 15 - 5
      end
    end

    context 'no matching rule in a metric' do
      let(:metrics) { { resolution_time_bhrs: 50 } }
      let(:action_data) do
        build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: {
              due_by: {
                any: [rule(field: 'resolution_time_bhrs', operator: 'greater_than', value: 100, score: -30)]
              }
            }
          }
        )
      end

      it 'contributes zero for a metric with no matching rule' do
        expect(service.call[:reliability_score]).to eq(100)
      end
    end

    context 'protips_display_overrides in persisted meta' do
      let(:overrides) { { resolution_time_bhrs: { unit: 'seconds', value: '2026-01-01T00:00:00Z' } } }
      let(:metrics) { { resolution_time_bhrs: 40 } }
      let(:action_data) do
        build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: {
              due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'equals', value: 40, score: -10)] }
            }
          }
        )
      end

      it 'stores overrides on meta and defaults nil keyword to empty hash' do
        svc = described_class.new(
          entity_metrics_hash: metrics,
          action_data: action_data,
          protips_display_overrides: overrides
        )
        result = svc.call
        expect(result[:meta][:protips_display_overrides]).to eq(overrides)

        svc_nil = described_class.new(entity_metrics_hash: metrics, action_data: action_data, protips_display_overrides: nil)
        expect(svc_nil.call[:meta][:protips_display_overrides]).to eq({})
      end
    end

    context 'metric block with empty rules array' do
      let(:action_data) do
        build_action_data(
          weightages: { reliability: 100, quality: 0, effort: 0 },
          conditions: {
            reliability: { due_by: { any: [] } }
          }
        )
      end

      it 'contributes zero adjustment' do
        expect(service.call[:reliability_score]).to eq(100)
      end
    end
  end

  describe 'score-to-level resolution' do
    let(:action_data) do
      build_action_data(
        weightages: { reliability: 100, quality: 0, effort: 0 },
        conditions: {
          reliability: {
            due_by: { any: [rule(field: 'resolution_time_bhrs', operator: 'equals', value: 1, score: score_delta)] }
          }
        }
      )
    end
    let(:metrics) { { resolution_time_bhrs: 1 } }

    context 'excellent band (76-100)' do
      let(:score_delta) { 0 }

      it 'maps 100 to SCORE_LEVEL_ENUM[:excellent]' do
        expect(service.call[:xla_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:excellent])
      end
    end

    context 'good band (51-75)' do
      let(:score_delta) { -40 } # 100 - 40 = 60

      it 'maps 60 to SCORE_LEVEL_ENUM[:good]' do
        result = service.call
        expect(result[:reliability_score]).to eq(60)
        expect(result[:reliability_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:good])
      end
    end

    context 'average band (26-50)' do
      let(:score_delta) { -60 } # 100 - 60 = 40

      it 'maps 40 to SCORE_LEVEL_ENUM[:average]' do
        result = service.call
        expect(result[:reliability_score]).to eq(40)
        expect(result[:reliability_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:average])
      end
    end

    context 'poor band (0-25)' do
      let(:score_delta) { -80 } # 100 - 80 = 20

      it 'maps 20 to SCORE_LEVEL_ENUM[:poor]' do
        result = service.call
        expect(result[:reliability_score]).to eq(20)
        expect(result[:reliability_score_level]).to eq(::XlaScore::SCORE_LEVEL_ENUM[:poor])
      end
    end

    it 'never returns a level for nil score (defensive)' do
      svc = described_class.new(entity_metrics_hash: {}, action_data: nil)
      expect(svc.call).to be_nil # guarded by top-level blank? check
    end
  end

  describe '#resolve_level (private)' do
    let(:bare_svc) do
      described_class.new(
        entity_metrics_hash: { xla_resolve_level_probe: true },
        action_data:       { theme_weightages: {}, conditions: {} }
      )
    end

    it 'returns nil without invoking bands when score is nil' do
      expect(bare_svc.send(:resolve_level, nil)).to be_nil
    end

    it 'returns nil when score matches no band (between? is always false, find returns nil)' do
      allow(bare_svc).to receive(:score_levels).and_return({ poor: { lower_bound: 0, upper_bound: 10 } })
      expect(bare_svc.send(:resolve_level, 95)).to be_nil
    end

    it 'walks score_levels until between? succeeds (earlier bounds false, later bounds true)' do
      allow(bare_svc).to receive(:score_levels).and_return(::XlaScore::DEFAULT_XLA_SCORE_LEVELS)
      expect(bare_svc.send(:resolve_level, 60)).to eq(::XlaScore::SCORE_LEVEL_ENUM[:good])
    end
  end

  describe 'field_type is used as entity_metrics lookup key' do
    let(:metrics) { { avg_agent_response_time: 500 } }
    let(:action_data) do
      build_action_data(
        weightages: { reliability: 0, quality: 100, effort: 0 },
        conditions: {
          quality: {
            avg_agent_response_time: {
              any: [rule(field: 'avg_agent_response_time', operator: 'equals', value: 500, score: -20)]
            }
          }
        }
      )
    end

    it 'dispatches via rule[:field_type] symbol against entity_metrics' do
      expect(service.call[:quality_score]).to eq(80)
    end
  end

  describe 'handles action_data with string keys (HashWithIndifferentAccess parity)' do
    # Production action_data arrives as HashWithIndifferentAccess. Ensure the
    # service handles both symbol and string access transparently (HWIA covers
    # this natively; plain string-keyed plain Hash would not, which is why we
    # require HWIA or symbol input).

    it 'accepts HashWithIndifferentAccess transparently' do
      data = {
        'theme_weightages' => { 'reliability' => 100, 'quality' => 0, 'effort' => 0 },
        'conditions' => {
          'reliability' => {
            'due_by' => {
              'any' => [{ 'operator' => 'equals', 'field_type' => 'resolution_time_bhrs', 'value' => 100, 'score' => -20, 'evaluate_on' => 'ticket' }]
            }
          }
        }
      }.with_indifferent_access

      result = described_class.new(entity_metrics_hash: { resolution_time_bhrs: 100 }, action_data: data).call
      expect(result[:reliability_score]).to eq(80)
    end
  end
end
