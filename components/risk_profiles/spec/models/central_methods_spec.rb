# frozen_string_literal: true

require_relative '../spec_helper'

# Test double with the same mixin stack semantics as IntelligentAssignment’s spec:
# exercise CentralMethods without persisting a RiskProfiles::RiskProfile row.
class RiskProfilesRiskProfileCentralMethodsSpecHelper
  include RiskProfiles::RiskProfile::CentralMethods

  def account
    Account.current
  end
end

RSpec.describe RiskProfiles::RiskProfile::CentralMethods, type: :model do
  let(:instance) { RiskProfilesRiskProfileCentralMethodsSpecHelper.new }

  before do
    allow(Sharding).to receive(:run_on_replica).and_yield
  end

  describe '#parse_model_changes' do
    context 'when score_conditions is not present' do
      it 'returns changes unchanged' do
        changes = { name: [nil, 'rp-1'] }
        expect(instance.parse_model_changes(changes)).to eq(changes)
      end
    end

    context 'when score_conditions is present' do
      let(:empty_score) do
        {
          field_conditions: {
            priority: {
              condition_groups: []
            }
          }
        }
      end

      it 'enriches old and new score_conditions inside Sharding.run_on_replica' do
        changes = {
          score_conditions: [empty_score, empty_score]
        }
        result = instance.parse_model_changes(changes.deep_dup)

        expect(result[:score_conditions]).to eq([empty_score, empty_score])
      end

      it 'accepts JSON string score_conditions and returns JSON strings when input was string' do
        json_old = { field_conditions: {} }.to_json
        json_new = { field_conditions: {} }.to_json
        changes = { score_conditions: [json_old, json_new] }

        result = instance.parse_model_changes(changes)

        expect(result[:score_conditions][0]).to be_a(String)
        expect(result[:score_conditions][1]).to be_a(String)
        expect(JSON.parse(result[:score_conditions][0], symbolize_names: true)).to eq(field_conditions: {})
      end

      it 'adds labels for default_priority condition values using constant lists' do
        allow(Itil::ChangeConstants).to receive(:priorities_list_name).and_return([[1, 'High'], [2, 'Medium']])

        score_hash = {
          field_conditions: {
            priority: {
              condition_groups: [
                {
                  score: 1,
                  conditions: [
                    {
                      name: 'priority',
                      operator: 'is',
                      value: '1',
                      evaluate_on: 'change',
                      field_type: 'default_priority'
                    }
                  ]
                }
              ]
            }
          }
        }

        changes = { score_conditions: [nil, score_hash] }
        result = instance.parse_model_changes(changes)

        new_side = result[:score_conditions][1]
        expect(new_side).to be_a(Hash)
        priority_condition = new_side[:field_conditions][:priority][:condition_groups][0][:conditions][0]
        expect(priority_condition[:label]).to eq(['High'])
      end
    end
  end

  describe '#enrich_score_conditions (private)' do
    it 'returns early when parsed root is not a hash (e.g. JSON array)' do
      json_array = [1, 2, 3].to_json
      expect(instance.send(:enrich_score_conditions, json_array)).to eq([1, 2, 3])
    end

    it 'returns early when field_conditions is not a hash' do
      data = { field_conditions: [] }
      expect(instance.send(:enrich_score_conditions, data)).to eq(data)

      expect(instance.send(:enrich_score_conditions, { field_conditions: nil })).to eq({ field_conditions: nil })
    end
  end

  describe '#collect_score_condition_entries (private)' do
    it 'flattens conditions from nested field_conditions / condition_groups' do
      field_conditions = {
        priority: {
          condition_groups: [
            { conditions: [{ name: 'priority', operator: 'is', value: '1' }] }
          ]
        }
      }
      entries = instance.send(:collect_score_condition_entries, field_conditions)
      expect(entries.size).to eq(1)
      expect(entries.first[:name]).to eq('priority')
    end

    it 'treats non-hash field_data as empty condition_groups' do
      expect(instance.send(:collect_score_condition_entries, { priority: [] })).to eq([])
      expect(instance.send(:collect_score_condition_entries, { priority: 'not-a-hash' })).to eq([])
    end

    it 'ignores non-hash entries inside condition_groups' do
      field_conditions = {
        priority: {
          condition_groups: [
            nil,
            { conditions: [{ name: 'priority', operator: 'is', value: '1' }] },
            'not-a-group',
            42
          ]
        }
      }
      entries = instance.send(:collect_score_condition_entries, field_conditions)
      expect(entries.size).to eq(1)
      expect(entries.first[:value]).to eq('1')
    end
  end
end
