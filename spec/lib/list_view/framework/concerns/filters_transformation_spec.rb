# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ListView::Framework::Concerns::FiltersTransformation, type: :unit do
  include FactoryBot::Syntax::Methods
  include AccountHelper

  let(:controller_class) do
    Class.new do
      include ListView::Framework::Concerns::FiltersTransformation

      attr_accessor :entity_config, :current_context, :item, :response_data, :meta
      attr_writer :current_user

      def starred_filter_field
        :starred_journey_request_filters
      end

      def current_user
        return @current_user if @current_user
        @current_user = create(:user, :agent)
      end

      def current_context
        @current_context ||= Account.current
      end
    end
  end

  let(:controller) { controller_class.new }
  let(:account) { create_test_account }
  let(:user) { create(:user, account: account) }
  let(:entity_config) { instance_double(ListView::Framework::EntityConfig) }

  before do
    account.make_current
    user.make_current
    controller.current_user = user
    controller.entity_config = entity_config

    allow(entity_config).to receive(:response_root_key).and_return('journey_request_filter')
    allow(entity_config).to receive(:response_attributes).and_return(%i[id name default user_id advanced])
  end

  describe '#transform_default_filter' do
    let(:default_filter) do
      {
        id: 'in_progress',
        name: 'In Progress',
        query_hash: [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }]
      }
    end

    before do
      allow(user).to receive(:starred_journey_request_filters).and_return([])
      allow(controller).to receive(:transform_query_hash).and_return([])
    end

    it 'transforms default filter' do
      result = controller.send(:transform_default_filter, default_filter)
      expect(result[:id]).to eq('in_progress')
      expect(result[:user_id]).to eq(user.id)
      expect(result[:is_starred]).to eq(false)
    end

    it 'marks filter as starred' do
      allow(user).to receive(:starred_journey_request_filters).and_return(['in_progress'])
      result = controller.send(:transform_default_filter, default_filter)
      expect(result[:is_starred]).to eq(true)
    end
  end

  describe '#transform_query_hash' do
    let(:query_hash) do
      [
        { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }
      ]
    end

    it 'transforms basic query hash' do
      allow(controller).to receive(:transform_query_hash_or_advanced).and_return([])
      controller.send(:transform_query_hash, query_hash)
      expect(controller).to have_received(:transform_query_hash_or_advanced).with(query_hash, advanced: false)
    end
  end

  describe '#transform_advanced_query_hash' do
    let(:advanced_query_hash) do
      {
        'all' => [
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }
        ]
      }
    end

    it 'transforms advanced query hash' do
      allow(controller).to receive(:transform_query_hash_or_advanced).and_return({ 'all' => [] })
      controller.send(:transform_advanced_query_hash, advanced_query_hash)
      expect(controller).to have_received(:transform_query_hash_or_advanced).with(advanced_query_hash, advanced: true)
    end

    it 'returns nil for nil input' do
      result = controller.send(:transform_advanced_query_hash, nil)
      expect(result).to be_nil
    end
  end

  describe '#apply_query_hash_transformation' do
    let(:result) { {} }
    let(:query_hash) { [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }] }
    let(:advanced_query_hash) { { 'all' => [] } }

    before do
      allow(controller).to receive(:transform_query_hash).and_return([{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }])
      allow(controller).to receive(:transform_advanced_query_hash).and_return({ 'all' => [] })
    end

    it 'applies basic query hash transformation' do
      controller.send(:apply_query_hash_transformation, result, query_hash, nil)
      expect(result[:query_hash]).to be_present
      expect(result[:advanced_query_hash]).to be_nil
      expect(result[:advanced]).to eq(false)
    end

    it 'applies advanced query hash transformation' do
      controller.send(:apply_query_hash_transformation, result, nil, advanced_query_hash)
      expect(result[:advanced_query_hash]).to be_present
      expect(result[:query_hash]).to be_nil
      expect(result[:advanced]).to eq(true)
    end

    it 'prioritizes advanced_query_hash over query_hash' do
      controller.send(:apply_query_hash_transformation, result, query_hash, advanced_query_hash)
      expect(result[:advanced_query_hash]).to be_present
      expect(result[:query_hash]).to be_nil
      expect(result[:advanced]).to eq(true)
    end
  end

  describe 'FiltersController#extract_query_hash and #extract_advanced_query_hash' do
    let(:filters_controller_class) do
      Class.new(ListView::Controllers::FiltersController) do
        attr_accessor :params, :entity_config

        def infer_entity_from_controller
          'journeys.journey_request_activity'
        end

        def cname
          'journey_request_activity_filter'
        end

        def current_user
          @current_user ||= User.current
        end

        def current_account
          Account.current
        end

        def current_context
          Account.current
        end

        def workspace_id_for_scope
          1
        end
      end
    end

    let(:filters_controller) { filters_controller_class.new }
    let(:filters_entity_config) do
      instance_double(
        ListView::Framework::EntityConfig,
        model_class_name: 'Journeys::JourneyRequestActivity',
        entity_name: 'journeys.journey_request_activity'
      )
    end

    before do
      filters_controller.entity_config = filters_entity_config
    end

    # Helper to build ActionController::Parameters (avoids IDE "Found extra argument" on .new(hash))
    def build_params(hash)
      ActionController::Parameters.new.tap { |p| p.merge!(hash) }
    end

    describe '#extract_query_hash' do
      it 'returns nil when query_hash is not present' do
        raw_params = build_params({})
        result = filters_controller.send(:extract_query_hash, raw_params)
        expect(result).to be_nil
      end

      it 'returns nil when query_hash is nil' do
        raw_params = build_params(query_hash: nil)
        result = filters_controller.send(:extract_query_hash, raw_params)
        expect(result).to be_nil
      end

      it 'extracts scalar value correctly (with_in operator)' do
        raw_params = build_params(
          query_hash: [
            { condition: 'inprogress_at', operator: 'with_in', value: 'six_months', type: 'default' }
          ]
        )
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result[0]['value']).to eq('six_months')
        expect(result[0]['operator']).to eq('with_in')
      end

      it 'extracts array of strings correctly (is_in operator)' do
        raw_params = build_params(
          query_hash: [
            { condition: 'status', operator: 'is_in', value: %w[1 2 3], type: 'default' }
          ]
        )
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result[0]['value']).to eq(%w[1 2 3])
        expect(result[0]['operator']).to eq('is_in')
      end

      it 'extracts array of hashes correctly (autocomplete is_in)' do
        raw_params = build_params(
          query_hash: [
            {
              condition: 'assignee_id',
              operator: 'is_in',
              value: [{ id: '1', label: 'John Doe' }, { id: '2', label: 'Jane Smith' }],
              type: 'default'
            }
          ]
        )
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result[0]['value']).to be_an(Array)
        expect(result[0]['value'].length).to eq(2)
        expect(result[0]['value'][0]['id']).to eq('1')
      end

      it 'extracts hash value correctly (is_between operator)' do
        raw_params = build_params(
          query_hash: [
            {
              condition: 'due_date',
              operator: 'is_between',
              value: { from: '2026-02-19T05:00:00Z', to: '2026-03-19T03:59:59Z' },
              type: 'default'
            }
          ]
        )
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result).to be_an(Array)
        expect(result.length).to eq(1)
        expect(result[0]['value']).to be_a(Hash)
        expect(result[0]['value']['from']).to eq('2026-02-19T05:00:00Z')
        expect(result[0]['value']['to']).to eq('2026-03-19T03:59:59Z')
      end

      it 'extracts mixed value types in single request' do
        raw_params = build_params(
          query_hash: [
            { condition: 'inprogress_at', operator: 'with_in', value: 'six_months', type: 'default' },
            { condition: 'journey_request_type', operator: 'is_in', value: ['1'], type: 'default', options: { column_name: 'journeyrequest.type' } },
            { condition: 'due_date', operator: 'is_between', value: { from: '2026-02-19', to: '2026-03-19' }, type: 'default' }
          ]
        )
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result.length).to eq(3)
        expect(result[0]['value']).to eq('six_months')
        expect(result[1]['value']).to eq(['1'])
        expect(result[2]['value']).to be_a(Hash)
      end

      # Covers line 199 TRUE branch: array item responds to to_unsafe_h (ActionController::Parameters)
      it 'handles array with Parameters items (line 199 true branch)' do
        inner_item = ActionController::Parameters.send(:new, 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'])
        raw_params = ActionController::Parameters.send(:new, 'query_hash' => [inner_item])
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result).to be_an(Array)
        expect(result[0]).to be_a(Hash)
        expect(result[0]['condition']).to eq('status')
      end

      # Covers line 200 FALSE branch: array item does NOT respond to to_unsafe_h (plain Hash)
      # Use plain Ruby Hash (not ActionController::Parameters) so item.respond_to?(:to_unsafe_h) is false
      it 'handles array with plain Hash items (line 200 false branch)' do
        plain_hash = { 'condition' => 'status', 'operator' => 'is', 'value' => '1' }
        # Use plain Ruby Hash with indifferent access - NOT ActionController::Parameters
        # This ensures the array items don't respond to to_unsafe_h
        raw_params = { query_hash: [plain_hash] }.with_indifferent_access
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result).to be_an(Array)
        expect(result[0]).to be_a(Hash)
        expect(result[0]['condition']).to eq('status')
        # Verify the item was returned as-is (not converted via to_unsafe_h)
        expect(plain_hash.respond_to?(:to_unsafe_h)).to be false
      end

      # Covers line 201 TRUE branch: non-array qh responds to to_unsafe_h (ActionController::Parameters)
      it 'converts non-array query_hash via to_unsafe_h (line 201 true branch)' do
        inner = { 'condition' => 'status', 'operator' => 'is', 'value' => '1' }
        raw_params = build_params('query_hash' => inner)
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result).to be_a(Hash)
        expect(result['condition']).to eq('status')
      end

      # Covers line 202 FALSE branch: non-array qh does NOT respond to to_unsafe_h (plain Hash)
      # Use plain Ruby Hash (not ActionController::Parameters) so qh.respond_to?(:to_unsafe_h) is false
      it 'returns plain Hash as-is when no to_unsafe_h (line 202 false branch)' do
        plain_hash = { 'condition' => 'status', 'operator' => 'is', 'value' => '1' }
        # Use plain Ruby Hash with indifferent access - NOT ActionController::Parameters
        # This ensures query_hash value doesn't respond to to_unsafe_h
        raw_params = { query_hash: plain_hash }.with_indifferent_access
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result).to be_a(Hash)
        expect(result['condition']).to eq('status')
        # Verify qh was returned as-is (not converted via to_unsafe_h)
        expect(plain_hash.respond_to?(:to_unsafe_h)).to be false
      end

      it 'returns empty array for empty query_hash' do
        raw_params = build_params(query_hash: [])
        result = filters_controller.send(:extract_query_hash, raw_params)

        expect(result).to eq([])
      end
    end

    describe '#extract_advanced_query_hash' do
      it 'returns nil when advanced_query_hash is not present' do
        raw_params = build_params({})
        result = filters_controller.send(:extract_advanced_query_hash, raw_params)
        expect(result).to be_nil
      end

      it 'returns nil when advanced_query_hash is nil' do
        raw_params = build_params(advanced_query_hash: nil)
        result = filters_controller.send(:extract_advanced_query_hash, raw_params)
        expect(result).to be_nil
      end

      it 'extracts all grouping correctly' do
        raw_params = build_params(
          advanced_query_hash: {
            all: [
              { condition: 'status', operator: 'is_in', value: ['1'] }
            ]
          }
        )
        result = filters_controller.send(:extract_advanced_query_hash, raw_params)

        expect(result).to be_a(Hash)
        expect(result['all']).to be_an(Array)
        expect(result['all'].length).to eq(1)
      end

      it 'extracts nested_fields correctly' do
        raw_params = build_params(
          advanced_query_hash: {
            all: [
              {
                condition: 'journey_config_id',
                operator: 'is_in',
                value: ['123'],
                nested_fields: {
                  all: [
                    { condition: 'cf_custom_field', operator: 'is', value: 'test' }
                  ]
                }
              }
            ]
          }
        )
        result = filters_controller.send(:extract_advanced_query_hash, raw_params)

        expect(result['all'][0]['nested_fields']).to be_a(Hash)
        expect(result['all'][0]['nested_fields']['all']).to be_an(Array)
      end
    end
  end

  # P0 coverage: FiltersController#filter_params (lines 149, 161, 165, 169, 199, 201)
  # Integration specs run in a separate container; unit specs here ensure coverage when lib specs run
  describe 'FiltersController#filter_params' do
    let(:filter_params_controller_class) do
      Class.new(ListView::Controllers::FiltersController) do
        attr_accessor :params, :entity_config

        def infer_entity_from_controller
          'journeys.journey_request_activity'
        end

        def cname
          'journey_request_activity_filter'
        end

        def current_user
          User.current
        end

        def current_account
          Account.current
        end

        def current_context
          Account.current
        end

        def workspace_id_for_scope
          1
        end
      end
    end

    let(:filter_params_controller) { filter_params_controller_class.new }
    let(:filter_params_entity_config) do
      instance_double(
        ListView::Framework::EntityConfig,
        model_class_name: 'Journeys::JourneyRequestActivity',
        entity_name: 'journeys.journey_request_activity'
      )
    end

    before do
      filter_params_controller.entity_config = filter_params_entity_config
      allow(Account).to receive(:current).and_return(account)
      User.current = user
    end

    def build_filter_params(inner_hash)
      hash = { 'journey_request_activity_filter' => inner_hash }
      ActionController::Parameters.send(:new, hash)
    end

    it 'extracts query_hash and advanced_query_hash (lines 149, 161, 168-169)' do
      filter_params_controller.params = build_filter_params(
        'name' => 'Test Filter',
        'visibility' => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        'query_hash' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'], 'type' => 'default' }]
      )

      result = filter_params_controller.send(:filter_params)

      expect(result[:query_hash]).to be_an(Array)
      expect(result[:query_hash].first['condition']).to eq('status')
      expect(result[:name]).to eq('Test Filter')
    end

    it 'extracts advanced_query_hash when present (lines 149, 168-169)' do
      filter_params_controller.params = build_filter_params(
        'name' => 'Advanced Filter',
        'visibility' => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        'advanced_query_hash' => { 'all' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'], 'type' => 'default' }] }
      )

      result = filter_params_controller.send(:filter_params)

      # filter_params returns ActionController::Parameters which wraps nested values; use to_h for type check
      expect(result[:advanced_query_hash].to_h).to be_a(Hash)
      expect(result[:advanced_query_hash]['all']).to be_an(Array)
      expect(result[:query_hash]).to be_nil
    end

    it 'restores query_hash to nil when query_hash is null and advanced_query_hash present (line 165)' do
      filter_params_controller.params = build_filter_params(
        'name' => 'Null query_hash',
        'visibility' => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        'query_hash' => nil,
        'advanced_query_hash' => { 'any' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'], 'type' => 'default' }] }
      )

      result = filter_params_controller.send(:filter_params)

      expect(result[:query_hash]).to be_nil
      expect(result[:advanced_query_hash]).to be_present
    end

    it 'restores advanced_query_hash to nil when advanced_query_hash is null and query_hash present (line 169)' do
      filter_params_controller.params = build_filter_params(
        'name' => 'Null advanced_query_hash',
        'visibility' => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        'query_hash' => [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'], 'type' => 'default' }],
        'advanced_query_hash' => nil
      )

      result = filter_params_controller.send(:filter_params)

      expect(result[:query_hash]).to be_present
      expect(result[:advanced_query_hash]).to be_nil
    end

    it 'handles non-array query_hash in filter_params flow (lines 199, 201)' do
      filter_params_controller.params = build_filter_params(
        'name' => 'Single condition',
        'visibility' => Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        'query_hash' => { 'condition' => 'status', 'operator' => 'is', 'value' => '1', 'type' => 'default' }
      )

      result = filter_params_controller.send(:filter_params)

      # filter_params returns ActionController::Parameters which wraps nested values; use to_h for type check
      expect(result[:query_hash].to_h).to be_a(Hash)
      expect(result[:query_hash]['condition']).to eq('status')
    end
  end

  describe 'QueryHashTransformer' do
    let(:transformer_entity_config) do
      instance_double(
        ListView::Framework::EntityConfig,
        date_fields: %w[created_at updated_at due_date inprogress_at],
        autocomplete_fields: %w[assignee_id requester_id journey_config_id],
        raw_id_fields: []
      )
    end

    it 'preserves scalar value in to_system_format (with_in)' do
      query_hash = [
        { condition: 'inprogress_at', operator: 'with_in', value: 'six_months', type: 'default' }
      ]
      transformer = ListView::Framework::QueryHashTransformer.new(query_hash, transformer_entity_config, account, false)
      result = transformer.to_system_format

      expect(result[0]['value']).to eq('six_months')
    end

    it 'preserves array values in to_system_format (is_in)' do
      query_hash = [
        { condition: 'status', operator: 'is_in', value: %w[1 2 3] }
      ]
      transformer = ListView::Framework::QueryHashTransformer.new(query_hash, transformer_entity_config, account, false)
      result = transformer.to_system_format

      expect(result[0]['value']).to be_an(Array)
      expect(result[0]['value']).to eq(%w[1 2 3])
    end

    it 'converts date range hash to string in to_system_format (is_between)' do
      query_hash = [
        {
          condition: 'due_date',
          operator: 'is_between',
          value: { from: '2026-02-19T05:00:00Z', to: '2026-03-19T03:59:59Z' }
        }
      ]
      transformer = ListView::Framework::QueryHashTransformer.new(query_hash, transformer_entity_config, account, false)
      result = transformer.to_system_format

      expect(result[0]['value']).to eq('2026-02-19T05:00:00Z - 2026-03-19T03:59:59Z')
    end

    it 'stores array of hashes as JSON for autocomplete is_in' do
      query_hash = [
        {
          condition: 'assignee_id',
          operator: 'is_in',
          value: [{ id: '1', label: 'John Doe' }, { id: '2', label: 'Jane Smith' }]
        }
      ]
      transformer = ListView::Framework::QueryHashTransformer.new(query_hash, transformer_entity_config, account, false)
      result = transformer.to_system_format

      expect(result[0]['value']).to be_a(String)
      parsed = JSON.parse(result[0]['value'])
      expect(parsed).to be_an(Array)
      expect(parsed[0]['id']).to eq('1')
    end
  end

  describe '#extract_legacy_filter_data' do
    let(:filter) do
      filter = account.custom_journey_request_filters.build(
        user_id: user.id
      )
      filter.name = 'Legacy Filter'
      filter.query_hash = [{ 'condition' => 'status', 'operator' => 'is_in', 'value' => ['1'] }]
      # Set legacy data fields as instance variables (used by serialize_to_params)
      filter.instance_variable_set(:@order, 'created_at')
      filter.instance_variable_set(:@order_type, 'desc')
      filter.instance_variable_set(:@per_page, 50)
      filter.visibility = {
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        user_id: user.id
      }
      filter.save!
      filter.reload
      # After save, the data is serialized, so verify it's in filter.data
      # The extract_legacy_filter_data reads from filter.data[:data_hash] and filter.data[:wf_order], etc.
      filter
    end

    it 'extracts legacy filter data' do
      result = controller.send(:extract_legacy_filter_data, filter)
      expect(result[:id]).to eq(filter.id)
      expect(result[:name]).to eq('Legacy Filter')
      expect(result[:query_hash]).to be_present
      expect(result[:order_by]).to eq('created_at')
      expect(result[:order_type]).to eq('desc')
      expect(result[:per_page]).to eq(50)
    end
  end
end
