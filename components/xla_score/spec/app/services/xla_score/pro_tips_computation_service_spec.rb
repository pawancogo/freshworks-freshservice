# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe XlaScore::ProTipsComputationService, type: :unit do
  def svc(meta:, action_data:, entity_active: true)
    described_class.new(meta: meta, action_data: action_data, entity_active: entity_active)
  end

  def rule(field_type:, operator:, value:, score:, unit: nil)
    r = { field_type: field_type, operator: operator, value: value, score: score }
    r[:unit] = unit if unit
    r
  end

  describe '#call' do
    it 'returns detailed_parameters and protips_sub_attributes keys' do
      meta = { metrics: {}, theme_weightages: { reliability: 100, quality: 0, effort: 0 } }
      action_data = { conditions: {} }
      out = svc(meta: meta, action_data: action_data).call
      expect(out.keys).to contain_exactly(:detailed_parameters, :protips_sub_attributes)
      expect(out[:detailed_parameters]).to eq([])
      expect(out[:protips_sub_attributes]).to eq([])
    end
  end

  describe 'resolve_state branches (via public entries)' do
    let(:base_conditions) do
      {
        reliability: {
          due_by: {
            any: [
              rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 100, score: -10)
            ]
          }
        }
      }
    end

    it 'uses BONUS when a matched reward rule fired' do
      meta = {
        metrics: {
          due_by: {
            matched_rule: rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 50, score: 5),
            current_value: 60
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: base_conditions }).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_BONUS)
      expect(row[:deviation_indicator]).to eq(XlaScore::INDICATOR_BONUS)
    end

    it 'prefers AT_RISK on the deduction tier over a matched reward when the value sits in the risk band' do
      reopen_conditions = {
        reliability: {
          reopen_rate: {
            any: [
              rule(field_type: 'reopen_rate', operator: 'greater_than_or_equal', value: 15, score: -30),
              rule(field_type: 'reopen_rate', operator: 'less_than_or_equal', value: 12, score: 10)
            ]
          }
        }
      }
      matched_reward = rule(field_type: 'reopen_rate', operator: 'less_than_or_equal', value: 12, score: 10)
      meta = {
        metrics: {
          reopen_rate: {
            matched_rule: matched_reward,
            current_value: 12
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: reopen_conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_AT_RISK)
      expect(row[:xla_policy_threshold]).to eq(15)
      expect(row[:deviation_indicator]).to eq(XlaScore::INDICATOR_STABLE)
    end

    it 'keeps BONUS when a reward matched but the deduction tier is not yet in the AT_RISK band' do
      reopen_conditions = {
        reliability: {
          reopen_rate: {
            any: [
              rule(field_type: 'reopen_rate', operator: 'greater_than_or_equal', value: 15, score: -30),
              rule(field_type: 'reopen_rate', operator: 'less_than_or_equal', value: 12, score: 10)
            ]
          }
        }
      }
      matched_reward = rule(field_type: 'reopen_rate', operator: 'less_than_or_equal', value: 12, score: 10)
      meta = {
        metrics: {
          reopen_rate: {
            matched_rule: matched_reward,
            current_value: 11
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: reopen_conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_BONUS)
      expect(row[:deviation_indicator]).to eq(XlaScore::INDICATOR_BONUS)
    end

    it 'does not override a matched reward with AT_RISK when entity_active is false' do
      reopen_conditions = {
        reliability: {
          reopen_rate: {
            any: [
              rule(field_type: 'reopen_rate', operator: 'greater_than_or_equal', value: 15, score: -30),
              rule(field_type: 'reopen_rate', operator: 'less_than_or_equal', value: 12, score: 10)
            ]
          }
        }
      }
      matched_reward = rule(field_type: 'reopen_rate', operator: 'less_than_or_equal', value: 12, score: 10)
      meta = {
        metrics: {
          reopen_rate: {
            matched_rule: matched_reward,
            current_value: 12
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: reopen_conditions }, entity_active: false).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_BONUS)
    end

    it 'does not include STATE_BONUS metrics in protips_sub_attributes' do
      meta = {
        metrics: {
          due_by: {
            matched_rule: rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 50, score: 5),
            current_value: 60
          }
        }
      }
      out = svc(meta: meta, action_data: { conditions: base_conditions }).call
      expect(out[:detailed_parameters].first[:sub_attribute_state]).to eq(XlaScore::STATE_BONUS)
      expect(out[:protips_sub_attributes]).to eq([])
    end

    it 'uses BREACHED when a matched deduction rule fired' do
      meta = {
        metrics: {
          due_by: {
            matched_rule: rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 80, score: -10),
            current_value: 90
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: base_conditions }).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_BREACHED)
      expect(row[:deviation_indicator]).to eq(XlaScore::INDICATOR_BREACHED)
    end

    it 'collapses to STABLE when entity_active is false even if value would be AT_RISK' do
      meta = {
        metrics: {
          due_by: {
            matched_rule: nil,
            current_value: 98
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: base_conditions }, entity_active: false).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_STABLE)
    end

    it 'marks AT_RISK when entity is active and deduction threshold is approaching (greater_than)' do
      meta = {
        metrics: {
          due_by: {
            matched_rule: nil,
            current_value: 98
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: base_conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_AT_RISK)
    end

    it 'uses BONUS_ELIGIBLE when only a reward tier applies and nothing matched' do
      conditions = {
        reliability: {
          due_by: {
            any: [
              rule(field_type: 'resolution_time_bhrs', operator: 'less_than', value: 10, score: 5)
            ]
          }
        }
      }
      meta = {
        metrics: {
          due_by: {
            matched_rule: nil,
            current_value: 50
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_BONUS_ELIGIBLE)
    end

    it 'falls back to STABLE when no deduction or reward rule applies' do
      conditions = {
        reliability: {
          due_by: {
            any: []
          }
        }
      }
      meta = {
        metrics: {
          due_by: {
            matched_rule: nil,
            current_value: 50
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_STABLE)
      expect(row[:xla_policy_threshold]).to be_nil
    end
  end

  describe 'display_override_for and thresholds' do
    let(:conditions) do
      {
        reliability: {
          due_by: {
            any: [
              rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 100, score: -10)
            ]
          }
        }
      }
    end

    it 'prefers protips_display_overrides over legacy display_overrides' do
      meta = {
        protips_display_overrides: { resolution_time_bhrs: { unit: 'seconds', value: '2020-01-01T00:00:00Z', elapsed_seconds: 50, threshold_basis: 100 } },
        display_overrides: { resolution_time_bhrs: { unit: 'ignored' } },
        metrics: {
          due_by: { matched_rule: nil, current_value: 98 }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }).call[:detailed_parameters].first
      expect(row[:unit]).to eq('seconds')
      expect(row[:value]).to eq('2020-01-01T00:00:00Z')
      expect(row[:deviation]).to eq(50.0) # |elapsed_seconds - scaled threshold|
    end

    it 'reads string keys from override maps' do
      meta = {
        'protips_display_overrides' => {
          'resolution_time_bhrs' => { unit: 'seconds', value: '2020-01-01T00:00:00Z', elapsed_seconds: 10, threshold_basis: 100 }
        },
        metrics: {
          due_by: { matched_rule: nil, current_value: 98 }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }).call[:detailed_parameters].first
      expect(row[:unit]).to eq('seconds')
    end

    it 'scales rule threshold when basis is numeric (percentage SLA)' do
      meta = {
        protips_display_overrides: { resolution_time_bhrs: { threshold_basis: 200 } },
        metrics: {
          due_by: { matched_rule: nil, current_value: 98 }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }).call[:detailed_parameters].first
      expect(row[:xla_policy_threshold]).to eq(200.0)
    end
  end

  describe 'nearest_rule and approaching_distance' do
    it 'returns nil when no rules match the requested score sign' do
      conditions = {
        reliability: {
          due_by: {
            any: [
              rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 200, score: -40),
              rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 100, score: -10)
            ]
          }
        }
      }
      meta = {
        metrics: {
          due_by: { matched_rule: nil, current_value: 'not-a-number' }
        }
      }
      # nearest_rule returns first negative rule when current_value not numeric
      row = svc(meta: meta, action_data: { conditions: conditions }).call[:detailed_parameters].first
      expect(row[:xla_policy_points]).to eq(-40)
    end

    it 'uses less_than approaching_distance when picking nearest reward' do
      conditions = {
        reliability: {
          due_by: {
            any: [
              rule(field_type: 'resolution_time_bhrs', operator: 'less_than', value: 10, score: 5),
              rule(field_type: 'resolution_time_bhrs', operator: 'less_than', value: 30, score: 3)
            ]
          }
        }
      }
      meta = {
        metrics: {
          due_by: { matched_rule: nil, current_value: 25 }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_BONUS_ELIGIBLE)
      expect(row[:xla_policy_points]).to eq(5)
    end

    it 'uses equals operator approaching_distance when comparing tiers' do
      conditions = {
        reliability: {
          due_by: {
            any: [
              rule(field_type: 'resolution_time_bhrs', operator: 'equals', value: 100, score: -10),
              rule(field_type: 'resolution_time_bhrs', operator: 'equals', value: 500, score: -5)
            ]
          }
        }
      }
      meta = {
        metrics: {
          due_by: { matched_rule: nil, current_value: 97 }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:xla_policy_points]).to eq(-10)
    end

    it 'falls back to worst |score| when all approaching distances are negative' do
      conditions = {
        reliability: {
          due_by: {
            any: [
              rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 200, score: -5),
              rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 300, score: -90)
            ]
          }
        }
      }
      meta = {
        metrics: {
          due_by: { matched_rule: nil, current_value: 500 }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:xla_policy_points]).to eq(-90)
    end
  end

  describe 'at_risk? operator branches' do
    let(:conditions_gt) do
      {
        reliability: {
          due_by: {
            any: [rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 100, score: -10)]
          }
        }
      }
    end

    it 'returns false for less_than deduction rules (explicit branch)' do
      conditions = {
        reliability: {
          due_by: {
            any: [rule(field_type: 'resolution_time_bhrs', operator: 'less_than', value: 10, score: -10)]
          }
        }
      }
      meta = {
        metrics: {
          due_by: { matched_rule: nil, current_value: 9 }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).not_to eq(XlaScore::STATE_AT_RISK)
    end

    it 'treats equals threshold with narrow band as AT_RISK' do
      conditions = {
        reliability: {
          due_by: {
            any: [rule(field_type: 'reopen_count', operator: 'equals', value: 100, score: -10)]
          }
        }
      }
      meta = {
        metrics: {
          due_by: { matched_rule: nil, current_value: 97 }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_AT_RISK)
    end

    it 'is not AT_RISK when current_value is non-numeric' do
      meta = {
        metrics: {
          due_by: { matched_rule: nil, current_value: nil }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions_gt }, entity_active: true).call[:detailed_parameters].first
      expect(row[:sub_attribute_state]).to eq(XlaScore::STATE_STABLE)
    end
  end

  describe 'normalize_threshold / normalize_unit (time units)' do
    let(:conditions) do
      {
        quality: {
          resp: {
            any: [
              rule(field_type: 'avg_agent_response_time', operator: 'greater_than', value: 1, unit: 'hours', score: -10)
            ]
          }
        }
      }
    end

    it 'converts hour-valued thresholds to seconds for comparisons' do
      meta = {
        metrics: {
          resp: {
            matched_rule: nil,
            current_value: 3_000
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:unit]).to eq('seconds')
      expect(row[:xla_policy_threshold]).to eq(3_600)
    end
  end

  describe 'compute_deviation' do
    it 'returns nil when basis or threshold is non-numeric' do
      conditions = {
        reliability: {
          due_by: {
            any: [rule(field_type: 'resolution_note', operator: 'equals', value: 1, score: -5)]
          }
        }
      }
      meta = {
        metrics: {
          due_by: {
            matched_rule: nil,
            current_value: true
          }
        }
      }
      row = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:detailed_parameters].first
      expect(row[:deviation]).to be_nil
    end
  end

  describe 'build_protips and protip_candidate?' do
    it 'caps protips at MAX_PROTIPS' do
      conditions = {
        reliability: {
          m1: {
            any: [rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 100, score: -10)]
          },
          m2: {
            any: [rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 90, score: -5)]
          },
          m3: {
            any: [rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 80, score: -3)]
          },
          m4: {
            any: [rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 70, score: -2)]
          },
          m5: {
            any: [rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 60, score: -1)]
          }
        }
      }
      meta = {
        metrics: {
          m1: { matched_rule: nil, current_value: 99 },
          m2: { matched_rule: nil, current_value: 89 },
          m3: { matched_rule: nil, current_value: 79 },
          m4: { matched_rule: nil, current_value: 69 },
          m5: { matched_rule: nil, current_value: 59 }
        }
      }
      tips = svc(meta: meta, action_data: { conditions: conditions }, entity_active: true).call[:protips_sub_attributes]
      expect(tips.size).to eq(XlaScore::MAX_PROTIPS)
    end

    it 'includes STABLE protips when entity_active is false (terminal ticket)' do
      conditions = {
        reliability: {
          calm: {
            any: [rule(field_type: 'resolution_time_bhrs', operator: 'greater_than', value: 1000, score: -10)]
          }
        }
      }
      meta = {
        metrics: {
          calm: { matched_rule: nil, current_value: 10 }
        }
      }
      tips = svc(meta: meta, action_data: { conditions: conditions }, entity_active: false).call[:protips_sub_attributes]
      expect(tips).to eq([{ sub_attribute: 'calm', position: 1 }])
    end
  end

  # Targeted examples for SimpleCov branch coverage on small predicates inside
  # private helpers (numeric guards, OPERATOR_ALIASES.fetch, ternaries).
  describe 'private helper branch coverage' do
    let(:helper_svc) { described_class.new(meta: {}, action_data: {}, entity_active: true) }

    describe '#resolve_display_threshold (line 151)' do
      it 'returns raw rule value when basis is not numeric' do
        r = helper_svc.send(
          :resolve_display_threshold,
          { value: 50 },
          { threshold_basis: '100' }
        )
        expect(r).to eq(50)
      end

      it 'returns raw rule value when rule value is not numeric' do
        r = helper_svc.send(
          :resolve_display_threshold,
          { value: 'x' },
          { threshold_basis: 100 }
        )
        expect(r).to eq('x')
      end

      it 'scales when both basis and rule value are numeric' do
        r = helper_svc.send(
          :resolve_display_threshold,
          { value: 40 },
          { threshold_basis: 200 }
        )
        expect(r).to eq(80.0)
      end
    end

    describe '#resolve_state_from_matched_rule matched_rule_score.positive? branch' do
      it 'returns STATE_BONUS when score is positive and deduction is not AT_RISK' do
        matched = { score: 5, operator: 'greater_than', value: 50 }
        deduction_rule = { operator: 'greater_than', value: 100, score: -10 }
        result = helper_svc.send(:resolve_state_from_matched_rule, matched, deduction_rule, 60)
        expect(result).to eq([XlaScore::STATE_BONUS, XlaScore::INDICATOR_BONUS, matched])
      end

      it 'returns nil when score is zero so the positive? guard is not taken' do
        matched = { score: 0, operator: 'greater_than', value: 50 }
        deduction_rule = { operator: 'greater_than', value: 100, score: -10 }
        result = helper_svc.send(:resolve_state_from_matched_rule, matched, deduction_rule, 60)
        expect(result).to be_nil
      end
    end

    describe '#nearest_rule filter_map threshold guard (line 180)' do
      it 'skips rules whose normalized threshold is not numeric but keeps numeric rules' do
        rules = [
          { operator: 'greater_than', value: 'bad', score: -10 },
          { operator: 'greater_than', value: 100, score: -5 }
        ]
        picked = helper_svc.send(:nearest_rule, rules, 95, sign: :negative)
        expect(picked[:score]).to eq(-5)
      end
    end

    describe '#approaching_distance OPERATOR_ALIASES.fetch (line 194)' do
      it 'uses an aliased operator token from the map' do
        d = helper_svc.send(
          :approaching_distance,
          50,
          { operator: 'greater_than_or_equal', value: 1, score: -1 },
          100
        )
        expect(d).to eq(50) # threshold - current_value
      end

      it 'falls through fetch default and returns nil when operator is unknown to the case' do
        d = helper_svc.send(
          :approaching_distance,
          50,
          { operator: 'totally_unknown_operator', value: 1, score: -1 },
          100
        )
        expect(d).to be_nil
      end
    end

    describe '#at_risk? numeric threshold guard (line 208)' do
      it 'returns false when normalized threshold is not numeric' do
        safe = helper_svc.send(
          :at_risk?,
          98,
          { operator: 'greater_than', value: 'nope', score: -10 }
        )
        expect(safe).to be(false)
      end

      it 'evaluates the operator branch when threshold is numeric' do
        risky = helper_svc.send(
          :at_risk?,
          98,
          { operator: 'greater_than', value: 100, score: -10 }
        )
        expect(risky).to be(true)
      end
    end

    describe '#normalize_unit ternary (line 237)' do
      it 'maps TIME_UNITS to seconds label' do
        expect(helper_svc.send(:normalize_unit, { unit: 'hours' })).to eq('seconds')
      end

      it 'passes non-time units through unchanged' do
        expect(helper_svc.send(:normalize_unit, { unit: 'percentage' })).to eq('percentage')
      end
    end

    describe '#protip_candidate? PROTIP_STATE_PRIORITY guard' do
      it 'rejects rows whose state is not in PROTIP_STATE_PRIORITY' do
        expect(
          helper_svc.send(:protip_candidate?, { sub_attribute_state: 'FAKE_STATE_FOR_SPEC' })
        ).to be(false)
      end

      it 'accepts rows in PROTIP_STATE_PRIORITY when entity is active' do
        expect(
          helper_svc.send(:protip_candidate?, { sub_attribute_state: XlaScore::STATE_AT_RISK })
        ).to be(true)
      end

      it 'accepts STATE_STABLE regardless of entity_active' do
        expect(
          helper_svc.send(:protip_candidate?, { sub_attribute_state: XlaScore::STATE_STABLE })
        ).to be(true)
        inactive_svc = described_class.new(meta: {}, action_data: {}, entity_active: false)
        expect(
          inactive_svc.send(:protip_candidate?, { sub_attribute_state: XlaScore::STATE_STABLE })
        ).to be(true)
      end

      it 'rejects STATE_BONUS (detailed view only)' do
        expect(
          helper_svc.send(:protip_candidate?, { sub_attribute_state: XlaScore::STATE_BONUS })
        ).to be(false)
      end
    end
  end
end
