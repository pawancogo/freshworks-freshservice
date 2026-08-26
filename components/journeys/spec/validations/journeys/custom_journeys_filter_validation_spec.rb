# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Journeys::CustomJourneysFilterValidation, type: :unit do
  include FactoryBot::Syntax::Methods
  include AccountHelper

  let(:account) { create_test_account }
  let(:user) { create(:user, account: account) }

  before do
    account.make_current
    user.make_current
  end

  # Helper method to create filters with proper visibility and model_class_name
  def create_journey_request_filter(account:, user:, **attrs)
    user.make_current
    filter = Journeys::Filters::CustomJourneyRequestFilter.new('journey_request')
    filter.account = account
    filter.name = attrs[:name] || 'Test Filter'
    filter.user = user
    filter.data = attrs[:data] || { data_hash: [] }
    filter.visibility = {
      visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
      user_id: user.id
    }
    filter.save!
    filter
  end

  describe 'validations' do
    describe 'name validation' do
      it 'requires name on create' do
        validator = described_class.new({}, nil)
        validator.action = :create
        expect(validator.valid?(:create)).to be false
        expect(validator.errors[:name]).to be_present
      end

      it 'allows blank name on update' do
        filter = create_journey_request_filter(account: account, user: user, name: 'Existing Filter', data: { data_hash: [] })
        # On update, query_hash is not required if not provided
        validator = described_class.new({ name: '' }, filter)
        validator.action = :update
        expect(validator.valid?(:update)).to be true
      end

      it 'validates name length' do
        long_name = 'a' * 256
        validator = described_class.new({ name: long_name }, nil)
        expect(validator.valid?).to be false
        expect(validator.errors[:name]).to be_present
      end
    end

    describe 'query_hash validation' do
      it 'requires query_hash when advanced_query_hash is blank' do
        validator = described_class.new({ name: 'Test', query_hash: nil }, nil)
        validator.action = :create
        expect(validator.valid?).to be false
        expect(validator.errors[:query_hash]).to be_present
      end

      it 'validates query_hash is an array' do
        validator = described_class.new({ name: 'Test', query_hash: 'not an array' }, nil)
        expect(validator.valid?).to be false
        expect(validator.errors[:query_hash]).to be_present
      end

      it 'allows query_hash to be blank when advanced_query_hash is present' do
        validator = described_class.new(
          {
            name: 'Test',
            query_hash: nil,
            advanced_query_hash: { 'all' => [] }
          },
          nil
        )
        expect(validator.valid?).to be true
      end
    end

    describe 'advanced_query_hash validation' do
      it 'validates advanced_query_hash structure' do
        validator = described_class.new(
          {
            name: 'Test',
            advanced_query_hash: { invalid: 'structure' }
          },
          nil
        )
        expect(validator.valid?).to be false
        expect(validator.errors[:advanced_query_hash]).to be_present
      end

      it 'accepts valid advanced_query_hash with all key' do
        validator = described_class.new(
          {
            name: 'Test',
            advanced_query_hash: {
              'all' => [
                { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'], 'type' => 'default' }
              ]
            }
          },
          nil
        )
        expect(validator.valid?).to be true
      end

      it 'accepts valid advanced_query_hash with any key' do
        validator = described_class.new(
          {
            name: 'Test',
            advanced_query_hash: {
              'any' => [
                { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'], 'type' => 'default' }
              ]
            }
          },
          nil
        )
        expect(validator.valid?).to be true
      end
    end

    describe 'visibility validation' do
      it 'requires visibility on create' do
        validator = described_class.new({ name: 'Test' }, nil)
        validator.action = :create
        expect(validator.valid?(:create)).to be false
        expect(validator.errors[:visibility]).to be_present
      end

      it 'validates visibility is a valid key' do
        validator = described_class.new(
          { name: 'Test', visibility: 999 },
          nil
        )
        validator.action = :create
        expect(validator.valid?(:create)).to be false
        expect(validator.errors[:visibility]).to be_present
      end
    end

    describe 'order_by validation' do
      it 'validates order_by is in sort_field_options' do
        validator = described_class.new(
          { name: 'Test', order_by: 'invalid_field' },
          nil
        )
        expect(validator.valid?).to be false
        expect(validator.errors[:order_by]).to be_present
      end
    end

    describe 'order_type validation' do
      it 'validates order_type is asc or desc' do
        validator = described_class.new(
          { name: 'Test', order_type: 'invalid' },
          nil
        )
        expect(validator.valid?).to be false
        expect(validator.errors[:order_type]).to be_present
      end
    end

    describe 'filter validation' do
      it 'validates filter exists' do
        validator = described_class.new({ filter: 'invalid_filter_id' }, nil)
        expect(validator.valid?).to be false
        expect(validator.errors[:filter]).to be_present
      end

      it 'accepts valid default filter' do
        account.make_current
        validator = described_class.new({ filter: 'in_progress' }, nil)
        # Only test filter validation, not all validations
        validator.valid?
        expect(validator.errors[:filter]).to be_blank
      end

      it 'accepts valid custom filter id' do
        account.make_current
        filter = create_journey_request_filter(account: account, user: user, name: 'Test Filter', data: { data_hash: [] })
        validator = described_class.new({ filter: filter.id.to_s }, nil)
        # Only test filter validation, not all validations
        validator.valid?
        expect(validator.errors[:filter]).to be_blank
      end
    end
  end

  describe '#validate_query_hash' do
    it 'calls validation helper' do
      validator = described_class.new(
        { name: 'Test', query_hash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }] },
        nil
      )
      expect(validator).to receive(:validate_request_filter_query_hash)
      validator.validate_query_hash
    end
  end

  describe '#validate_advanced_query_hash' do
    it 'calls validation helper' do
      validator = described_class.new(
        {
          name: 'Test',
          advanced_query_hash: { 'all' => [] }
        },
        nil
      )
      expect(validator).to receive(:validate_adv_request_filter_query_hash)
      validator.validate_advanced_query_hash
    end
  end
end
