# frozen_string_literal: true

require 'rails_helper'

RSpec.describe IntelligentAssignment::CentralMethods, type: :model do
  # Create a real class that includes the module
  class TestAssignmentPolicy
    include IntelligentAssignment::CentralMethods
    include Helpdesk::BaseLevelPolicy::CentralMethods
    def parse_model_changes_base(changes)
      changes.merge(base_parsed: true)
    end
  end

  let(:instance) { TestAssignmentPolicy.new }
  let(:base_changes) do
    {
      id: [nil, 32],
      name: [nil, 'rspec policy'],
      description: [nil, ''],
      account_id: [nil, 4444446],
      data: [
        {},
        {
          assignment_config: {
            availability: true,
            load_score: 70,
            skill_score: 30
          },
          conditions: {
            all: [
              { name: 'impact', operator: 'is', value: '1', evaluate_on: 'ticket' },
              { name: 'subject', operator: 'is', value: 'HI vaithi', evaluate_on: 'ticket' },
              { name: 'source', operator: 'includes', value: %w[5 6], evaluate_on: 'ticket' },
              { name: 'status', operator: 'is', value: '4', evaluate_on: 'ticket' },
              { name: 'first_name', operator: 'is', value: 'Vaithi hi', evaluate_on: 'requester' },
              { name: 'phone', operator: 'is_not', value: '43899779090', evaluate_on: 'requester' },
              { name: 'time_zone', operator: 'is', value: 'International Date Line West', evaluate_on: 'requester' }
            ]
          }
        }
      ],
      position: [nil, 28],
      module_type: [nil, 'ticket'],
      created_at: [nil, '2025-08-24T19:37:54+05:30'],
      updated_at: [nil, '2025-08-24T19:37:54+05:30']
    }
  end

  before do
    allow(Sharding).to receive(:run_on_replica).and_yield
  end

  describe '#parse_model_changes' do
    context 'when data is present with conditions' do
      let(:changes) { base_changes.dup }

      it 'processes data and merges with base changes' do
        result = instance.parse_model_changes(changes)

        expect(result[:assignment_config]).to be_present
        expect(result[:requester_field_conditions]).to be_present
        expect(result[:data]).to be_nil
      end

      it 'calls fetch_condition with data' do
        response = instance.parse_model_changes(changes)
        expect(response).to be_present
        expect(response[:assignment_config]).to be_present
        expect(response[:requester_field_conditions]).to be_present
        expect(response[:conditions]).to be_present
      end
    end

    context 'when data is present but conditions are empty' do
      let(:changes) do
        base_changes.merge(
          data: [
            {},
            { assignment_config: { availability: true } }
          ]
        )
      end

      it 'does not call fetch_condition when conditions are not present' do
        expect(instance).not_to receive(:fetch_condition)
        result = instance.parse_model_changes(changes)

        # Since there are no conditions, requester_field_conditions should be empty
        expect(result[:assignment_config]).to be_present
        expect(result[:requester_field_conditions]).to eq({})
        expect(result[:data]).to be_nil
      end
    end

    context 'when data is not present' do
      let(:changes) { base_changes.except(:data) }

      it 'returns changes without processing when data is not present' do
        expect(instance).not_to receive(:fetch_condition)
        expect(instance).not_to receive(:fetch_assignment_config)
        expect(instance).not_to receive(:extract_and_remove_requester_conditions)

        result = instance.parse_model_changes(changes)

        expect(result).to eq(changes)
        expect(result[:data]).to be_nil
      end
    end
  end

  describe '#fetch_condition' do
    let(:data) do
      [
        { conditions: { all: [{ name: 'impact', operator: 'is', value: '1' }] } },
        { conditions: { all: [{ name: 'subject', operator: 'is', value: 'HI vaithi' }] } }
      ]
    end

    it 'extracts conditions from data array' do
      result = instance.fetch_condition(data)

      expect(result).to eq({
        conditions: [
          { all: [{ name: 'impact', operator: 'is', value: '1' }] },
          { all: [{ name: 'subject', operator: 'is', value: 'HI vaithi' }] }
        ]
      })
    end

    context 'when data items have no conditions' do
      let(:data) do
        [
          { other_field: 'value' },
          { conditions: { all: [{ name: 'impact', operator: 'is', value: '1' }] } }
        ]
      end

      it 'handles missing conditions gracefully' do
        result = instance.fetch_condition(data)

        expect(result).to eq({
          conditions: [
            nil,
            { all: [{ name: 'impact', operator: 'is', value: '1' }] }
          ]
        })
      end
    end

    context 'when data is empty' do
      let(:data) { [] }

      it 'returns empty conditions hash' do
        result = instance.fetch_condition(data)

        expect(result).to eq({ conditions: [] })
      end
    end
  end

  describe '#fetch_assignment_config' do
    let(:data) do
      [
        { assignment_config: { availability: false, load_score: 100 } },
        { assignment_config: { availability: true, load_score: 70, skill_score: 30 } },
        { assignment_config: { availability: true, load_score: 70, skill_score: 25 } }
      ]
    end

    it 'extracts assignment configs and finds changing values' do
      result = instance.fetch_assignment_config(data)

      expect(result).to include(
        availability: [false, true, true],
        skill_score: [nil, 30, 25]
      )
      expect(result).to have_key(:load_score)
    end

    context 'when assignment_config is missing from some items' do
      let(:data) do
        [
          { assignment_config: { availability: true } },
          { other_field: 'value' },
          { assignment_config: { availability: false } }
        ]
      end

      it 'handles missing assignment_config gracefully' do
        result = instance.fetch_assignment_config(data)

        expect(result).to eq({
          availability: [true, nil, false]
        })
      end
    end

    context 'when all assignment_configs are identical' do
      let(:data) do
        [
          { assignment_config: { availability: true, load_score: 70 } },
          { assignment_config: { availability: true, load_score: 70 } },
          { assignment_config: { availability: true, load_score: 70 } }
        ]
      end

      it 'returns empty hash when no values are changing' do
        result = instance.fetch_assignment_config(data)

        expect(result).to eq({})
      end
    end

    context 'when data is empty' do
      let(:data) { [] }

      it 'returns empty hash' do
        result = instance.fetch_assignment_config(data)

        expect(result).to eq({})
      end
    end

    context 'when assignment_configs are empty' do
      let(:data) do
        [
          { assignment_config: {} },
          { assignment_config: {} },
          { assignment_config: {} }
        ]
      end

      it 'returns empty hash' do
        result = instance.fetch_assignment_config(data)

        expect(result).to eq({})
      end
    end
  end

  describe '#extract_and_remove_requester_conditions' do
    let(:conditions) do
      {
        match_type: 'all',
        impact: [
          { name: 'impact', operator: 'is', value: '1', evaluate_on: 'ticket' }
        ],
        first_name: [
          { name: 'first_name', operator: 'is', value: 'Vaithi hi', evaluate_on: 'requester' }
        ],
        phone: [
          { name: 'phone', operator: 'is_not', value: '43899779090', evaluate_on: 'requester' }
        ],
        source: [
          { name: 'source', operator: 'includes', value: %w[5 6], evaluate_on: 'ticket' }
        ]
      }
    end

    it 'separates requester and ticket conditions' do
      result = instance.extract_and_remove_requester_conditions(conditions)

      expect(result).to eq({
        first_name: [
          { name: 'first_name', operator: 'is', value: 'Vaithi hi', evaluate_on: 'requester' }
        ],
        phone: [
          { name: 'phone', operator: 'is_not', value: '43899779090', evaluate_on: 'requester' }
        ]
      })
    end

    it 'modifies original conditions to remove requester conditions' do
      instance.extract_and_remove_requester_conditions(conditions)

      expect(conditions).to eq({
        match_type: 'all',
        impact: [
          { name: 'impact', operator: 'is', value: '1', evaluate_on: 'ticket' }
        ],
        source: [
          { name: 'source', operator: 'includes', value: %w[5 6], evaluate_on: 'ticket' }
        ]
      })
    end

    it 'preserves match_type in conditions' do
      instance.extract_and_remove_requester_conditions(conditions)

      expect(conditions[:match_type]).to eq('all')
    end

    context 'when conditions are blank' do
      let(:conditions) { nil }

      it 'returns empty hash for blank conditions' do
        result = instance.extract_and_remove_requester_conditions(conditions)

        expect(result).to eq({})
      end
    end

    context 'when conditions are empty hash' do
      let(:conditions) { {} }

      it 'returns empty hash for empty conditions' do
        result = instance.extract_and_remove_requester_conditions(conditions)

        expect(result).to eq({})
      end
    end

    context 'when all conditions are ticket conditions' do
      let(:conditions) do
        {
          match_type: 'all',
          impact: [
            { name: 'impact', operator: 'is', value: '1', evaluate_on: 'ticket' }
          ],
          source: [
            { name: 'source', operator: 'includes', value: %w[5 6], evaluate_on: 'ticket' }
          ]
        }
      end

      it 'returns empty hash when no requester conditions exist' do
        result = instance.extract_and_remove_requester_conditions(conditions)

        expect(result).to eq({})
        expect(conditions).to eq({
          match_type: 'all',
          impact: [
            { name: 'impact', operator: 'is', value: '1', evaluate_on: 'ticket' }
          ],
          source: [
            { name: 'source', operator: 'includes', value: %w[5 6], evaluate_on: 'ticket' }
          ]
        })
      end
    end

    context 'when all conditions are requester conditions' do
      let(:conditions) do
        {
          match_type: 'all',
          first_name: [
            { name: 'first_name', operator: 'is', value: 'Vaithi hi', evaluate_on: 'requester' }
          ],
          phone: [
            { name: 'phone', operator: 'is_not', value: '43899779090', evaluate_on: 'requester' }
          ]
        }
      end

      it 'extracts all conditions and leaves only match_type' do
        result = instance.extract_and_remove_requester_conditions(conditions)

        expect(result).to eq({
          first_name: [
            { name: 'first_name', operator: 'is', value: 'Vaithi hi', evaluate_on: 'requester' }
          ],
          phone: [
            { name: 'phone', operator: 'is_not', value: '43899779090', evaluate_on: 'requester' }
          ]
        })
        expect(conditions).to eq({
          match_type: 'all'
        })
      end
    end

    context 'when conditions have mixed evaluate_on values' do
      let(:conditions) do
        {
          match_type: 'all',
          field: [
            { name: 'field', operator: 'is', value: 'value1', evaluate_on: 'ticket' },
            { name: 'field', operator: 'is', value: 'value2', evaluate_on: 'requester' },
            { name: 'field', operator: 'is', value: 'value3', evaluate_on: 'ticket' }
          ]
        }
      end

      it 'correctly separates mixed conditions' do
        result = instance.extract_and_remove_requester_conditions(conditions)

        expect(result).to eq({
          field: [
            { name: 'field', operator: 'is', value: 'value2', evaluate_on: 'requester' }
          ]
        })
        expect(conditions).to eq({
          match_type: 'all',
          field: [
            { name: 'field', operator: 'is', value: 'value1', evaluate_on: 'ticket' },
            { name: 'field', operator: 'is', value: 'value3', evaluate_on: 'ticket' }
          ]
        })
      end
    end
  end

  describe 'integration scenarios' do
    context 'when processing complete assignment policy changes' do
      let(:changes) { base_changes.dup }

      it 'processes all components correctly' do
        result = instance.parse_model_changes(changes)

        expect(result[:assignment_config]).to be_present
        expect(result[:requester_field_conditions]).to be_present
        expect(result[:data]).to be_nil
      end

      it 'correctly extracts requester field conditions' do
        result = instance.parse_model_changes(changes)

        expect(result[:requester_field_conditions]).to include('first_name')
        expect(result[:requester_field_conditions]).to include('phone')
        expect(result[:requester_field_conditions]).to include('time_zone')
      end

      it 'correctly extracts assignment config changes' do
        result = instance.parse_model_changes(changes)

        expect(result[:assignment_config]).to include(:availability)
        expect(result[:assignment_config]).to include(:load_score)
        expect(result[:assignment_config]).to include(:skill_score)
      end
    end

    context 'when processing changes with no requester conditions' do
      let(:changes) do
        base_changes.merge(
          data: [
            {},
            {
              assignment_config: { availability: true },
              conditions: {
                all: [
                  { name: 'impact', operator: 'is', value: '1', evaluate_on: 'ticket' },
                  { name: 'subject', operator: 'is', value: 'HI vaithi', evaluate_on: 'ticket' }
                ]
              }
            }
          ]
        )
      end

      it 'returns empty requester field conditions' do
        result = instance.parse_model_changes(changes)

        expect(result[:requester_field_conditions]).to eq({})
      end
    end

    context 'when processing changes with no assignment config' do
      let(:changes) do
        base_changes.merge(
          data: [
            {},
            {
              conditions: {
                all: [
                  { name: 'impact', operator: 'is', value: '1', evaluate_on: 'ticket' }
                ]
              }
            }
          ]
        )
      end

      it 'returns empty assignment config' do
        result = instance.parse_model_changes(changes)

        expect(result[:assignment_config]).to eq({})
      end
    end
  end
end
