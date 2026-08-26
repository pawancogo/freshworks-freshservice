# frozen_string_literal: true

require 'spec_helper'

# P0 coverage: FilterValidator visibility validation (lines 61-66)
# - validate_visibility: return unless action == :create
# - validate_visibility: params[:visibility].nil? check
# Also covers activity_id as valid filterable field
RSpec.describe ListView::Framework::FilterValidator, type: :unit do
  include FactoryBot::Syntax::Methods
  include AccountHelper

  let(:account) { create_test_account }
  let(:entity_config) do
    ListView::Framework::EntityRegistry.get_config('journeys.journey_request_activity')
  end

  before do
    account.make_current
  end

  describe '#validate_visibility' do
    context 'when action is :create' do
      # Covers line 62 FALSE branch: action == :create, so we proceed
      # Covers line 64 TRUE branch: visibility is nil
      it 'returns error when visibility is nil (lines 62, 64-65)' do
        params = {
          name: 'Test Filter',
          visibility: nil,
          query_hash: [
            { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
          ]
        }

        validator = described_class.new(params, entity_config, :create)
        expect(validator.valid?).to be false
        expect(validator.errors[:visibility]).to eq(['This field cannot be empty'])
      end

      # Covers line 62 FALSE branch: action == :create, so we proceed
      # Covers line 64 FALSE branch: visibility is NOT nil
      it 'does not return error when visibility is present (line 64 false branch)' do
        params = {
          name: 'Test Filter',
          visibility: 3,
          query_hash: [
            { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
          ]
        }

        validator = described_class.new(params, entity_config, :create)
        expect(validator.valid?).to be true
        expect(validator.errors[:visibility]).to be_nil
      end

      # Covers line 64 FALSE branch with visibility = 0 (falsy but not nil)
      it 'does not return error when visibility is 0 (line 64 false branch - falsy value)' do
        params = {
          name: 'Test Filter',
          visibility: 0,
          query_hash: [
            { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
          ]
        }

        validator = described_class.new(params, entity_config, :create)
        expect(validator.valid?).to be true
        expect(validator.errors[:visibility]).to be_nil
      end
    end

    context 'when action is :update' do
      # Covers line 62 TRUE branch: action != :create, so we return early
      it 'skips visibility validation for update action (line 62 true branch)' do
        params = {
          name: 'Updated Filter',
          visibility: nil,
          query_hash: [
            { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
          ]
        }

        validator = described_class.new(params, entity_config, :update)
        expect(validator.valid?).to be true
        expect(validator.errors[:visibility]).to be_nil
      end

      it 'allows update without visibility' do
        params = {
          name: 'Updated Filter',
          query_hash: [
            { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
          ]
        }

        validator = described_class.new(params, entity_config, :update)
        expect(validator.valid?).to be true
        expect(validator.errors[:visibility]).to be_nil
      end
    end
  end

  describe 'activity_id as filterable field' do
    it 'accepts activity_id in query_hash for basic filters' do
      params = {
        name: 'Filter with activity_id',
        visibility: 3,
        query_hash: [
          {
            condition: 'activity_id',
            operator: 'is_in',
            value: [{ id: '6', value: 'Activity Name' }],
            type: 'default'
          }
        ]
      }

      validator = described_class.new(params, entity_config, :create)
      expect(validator.valid?).to be true
      expect(validator.errors).to be_empty
    end

    it 'accepts activity_id in advanced_query_hash' do
      params = {
        name: 'Advanced Filter with activity_id',
        visibility: 3,
        advanced_query_hash: {
          all: [
            {
              condition: 'basic-filters',
              all: [
                {
                  condition: 'activity_id',
                  operator: 'is_in',
                  value: [{ id: '6', value: 'Activity Name' }],
                  type: 'default'
                }
              ]
            }
          ]
        }
      }

      validator = described_class.new(params, entity_config, :create)
      expect(validator.valid?).to be true
      expect(validator.errors).to be_empty
    end
  end

  describe 'complete validation scenarios' do
    it 'returns multiple errors when name and visibility are missing on create' do
      params = {
        query_hash: [
          { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }
        ]
      }

      validator = described_class.new(params, entity_config, :create)
      expect(validator.valid?).to be false
      expect(validator.errors[:name]).to eq(['is required'])
      expect(validator.errors[:visibility]).to eq(['This field cannot be empty'])
    end

    it 'validates successfully with all required fields' do
      params = {
        name: 'Complete Filter',
        visibility: 3,
        order_by: 'inprogress_at',
        order_type: 'desc',
        query_hash: [
          { condition: 'status', operator: 'is_in', value: ['1'], type: 'default' },
          { condition: 'activity_id', operator: 'is_in', value: [{ id: '1', value: 'Activity' }], type: 'default' }
        ]
      }

      validator = described_class.new(params, entity_config, :create)
      expect(validator.valid?).to be true
      expect(validator.errors).to be_empty
    end
  end
end
