# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::AdvancedFilterMethods, type: :module do
  let(:dummy_class) do
    Class.new do
      include Itil::AdvancedFilterMethods

      attr_accessor :params, :request, :cname

      def initialize(params = {}, request = nil, cname = 'change')
        @params = ::ActionController::Parameters.new(params)
        @request = request
        @cname = cname
      end

      # Stub methods that would normally come from controller
      def filters_v2?
        true
      end

      def fetch_from_es?
        true
      end

      def fallback_db?
        false
      end

      def ember_custom_search?
        params['advanced_data_hash'].present?
      end
    end
  end

  let(:mock_request) { double('Request', request_id: 'test-request-id') }
  let(:initial_params) do
    {
      'filter_name' => 'all_open',
      'page' => '2',
      'per_page' => '30',
      'data_hash' => [
        { 'condition' => 'status', 'operator' => 'is_in', 'value' => 2 }
      ]
    }
  end
  let(:instance) { dummy_class.new(initial_params, mock_request) }
  let(:objects_list) { double('ObjectsList') }
  let(:filter) { 'Itil::CustomFilter' }

  describe '#get_fallback_filter_class' do
    # Classification: High Importance
    # Impact: Ensures correct filter constants are used for fallback
    it 'returns CustomChangeFilter when cname is change' do
      instance.cname = 'change'

      result = instance.send(:get_fallback_filter_class)

      expect(result).to eq(::Itil::Filters::CustomChangeFilter)
    end

    # Classification: High Importance
    # Impact: Ensures correct filter constants are used for release fallback
    it 'returns CustomReleaseFilter when cname is release' do
      instance.cname = 'release'

      result = instance.send(:get_fallback_filter_class)

      expect(result).to eq(::Itil::Filters::CustomReleaseFilter)
    end
  end

  describe '#build_fallback_filter_params' do
    before do
      allow(::Workspace).to receive(:multi_workspace_mode?).and_return(false)
    end

    # Scenario: Building fallback params with my_open filter
    # Impact: Core fallback logic for ES failures
    it 'returns ActionController::Parameters with my_open filter' do
      result = instance.send(:build_fallback_filter_params)

      expect(result).to be_a(::ActionController::Parameters)
      expect(result['filter_name']).to eq('my_open')
    end

    # Scenario: Resets page to 1 during fallback (line 51)
    # Impact: Prevents pagination errors in fallback mode
    it 'sets page to 1 in the fallback params' do
      result = instance.send(:build_fallback_filter_params)

      expect(result['page']).to eq(1)
      expect(instance.params['page']).to eq(1)
    end

    # Scenario: Deep duplication of params (line 53)
    # Impact: Prevents mutation of original params
    it 'creates a deep copy of original params' do
      original_data_hash = instance.params['data_hash']

      result = instance.send(:build_fallback_filter_params)

      expect(result['data_hash']).not_to be(original_data_hash)
      expect(result['data_hash']).not_to eq(original_data_hash)
    end

    # Scenario: Sets filter_name to my_open (line 55)
    # Impact: Ensures safe fallback filter is used
    it 'sets filter_name to my_open' do
      result = instance.send(:build_fallback_filter_params)

      expect(result['filter_name']).to eq('my_open')
    end

    # Scenario: Builds data_hash with my_open conditions (lines 56-61)
    # Impact: Ensures correct filter conditions for fallback
    it 'includes all required data_hash conditions for my_open' do
      result = instance.send(:build_fallback_filter_params)
      data_hash = result['data_hash']

      expect(data_hash).to be_an(::Array)
      expect(data_hash.length).to eq(4)

      # Check status condition
      status_condition = data_hash.find { |h| h['condition'] == 'status' }
      expect(status_condition['condition']).to eq('status')
      expect(status_condition['operator']).to eq('is_in')
      expect(status_condition['value']).to eq(1)

      # Check owner_id condition
      owner_condition = data_hash.find { |h| h['condition'] == 'owner_id' }
      expect(owner_condition['condition']).to eq('owner_id')
      expect(owner_condition['operator']).to eq('is_in')
      expect(owner_condition['value']).to eq('-1,0')

      # Check deleted condition
      deleted_condition = data_hash.find { |h| h['condition'] == 'deleted' }
      expect(deleted_condition['condition']).to eq('deleted')
      expect(deleted_condition['operator']).to eq('is')
      expect(deleted_condition['value']).to eq(false)

      # Check created_at condition
      created_condition = data_hash.find { |h| h['condition'] == 'created_at' }
      expect(created_condition['condition']).to eq('created_at')
      expect(created_condition['operator']).to eq('is_greater_than')
      expect(created_condition['value']).to eq('six_months')
    end

    # Scenario: Returns ActionController::Parameters (line 63)
    # Impact: Ensures params compatibility with Rails controllers
    it 'returns an ActionController::Parameters object' do
      result = instance.send(:build_fallback_filter_params)

      expect(result).to be_a(::ActionController::Parameters)
      expect(result.class.name).to eq('ActionController::Parameters')
    end

    # Scenario: Preserves other params from original request
    # Impact: Maintains pagination and other necessary parameters
    it 'preserves original params structure while overriding filter-specific values' do
      instance.params['per_page'] = '50'
      instance.params['include'] = %w[agent requester]

      result = instance.send(:build_fallback_filter_params)

      expect(result['per_page']).to eq('50')
      expect(result['include']).to eq(%w[agent requester])
    end
  end

  describe '#handle_es_search_errors' do
    let(:matched_records) { double('MatchedRecords', size: 5) }
    let(:es_filter_obj) { double('EsFilterObj', count: nil, 'count=': nil) }

    before do
      allow(objects_list).to receive(:filter_records).and_return(matched_records)
    end

    context 'when no errors occur' do
      # Scenario: Successful ES query without errors
      # Impact: Normal operation when ES is working correctly
      it 'yields the block and returns the result' do
        result = instance.send(:handle_es_search_errors, objects_list, filter) do
          [1, 2, 3]
        end

        expect(result).to eq([1, 2, 3])
      end
    end

    context 'when SearchService error occurs' do
      let(:error) { ::SearchService::Errors::RequestTimedOutException.new('ES failed') }

      before do
        allow(::Rails.logger).to receive(:info)
        allow(::NewRelic::Agent).to receive(:notice_error)
        allow(::Account).to receive(:current).and_return(double(id: 123))
        allow(::User).to receive(:current).and_return(double(id: 456))
        allow(::Workspace).to receive(:multi_workspace_mode?).and_return(false)
      end

      # Scenario: Falls back when filter is not my_open (line 43)
      # Impact: Ensures build_fallback_filter_params is called
      it 'calls build_fallback_filter_params when filter is not my_open' do
        expect(instance).to receive(:build_fallback_filter_params).and_call_original
        expect(objects_list).to receive(:filter_records) do |args|
          expect(args[:params]['filter_name']).to eq('my_open')
          matched_records
        end

        instance.send(:handle_es_search_errors, objects_list, filter) do
          raise error
        end
      end

      # Scenario: Uses original params when filter is already my_open (line 43)
      # Impact: Avoids building fallback params when already using safe filter
      it 'uses original params when filter_name is already my_open' do
        instance.params['filter_name'] = 'my_open'
        instance.params.delete('data_hash')
        instance.params.delete('advanced_data_hash')

        expect(instance).not_to receive(:build_fallback_filter_params)
        expect(objects_list).to receive(:filter_records).with(
          hash_including(params: instance.params)
        ).and_return(matched_records)

        instance.send(:handle_es_search_errors, objects_list, filter) do
          raise error
        end
      end

      it 'sets @timeout_error_msg and calls build_fallback_filter_params even when error is not SearchService::Errors::RequestTimedOutException' do
        expect(instance.instance_variable_get(:@timeout_error_msg)).to be_nil
        expect(instance).to receive(:build_fallback_filter_params).and_call_original

        instance.send(:handle_es_search_errors, objects_list, filter) do
          raise ::StandardError.new('ES failed')
        end

        expect(instance.instance_variable_get(:@timeout_error_msg)).to eq('SearchService Error - ES failed')
      end

      it 'uses fallback params when filter_name is already my_open and ember_custom_search? is true' do
        instance.params['filter_name'] = 'my_open'
        instance.params['advanced_data_hash'] = [
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => 2 }
        ]

        expect(instance).to receive(:build_fallback_filter_params).and_call_original
        expect(objects_list).to receive(:filter_records) do |args|
          expect(args[:params]['filter_name']).to eq('my_open')
          matched_records
        end

        instance.send(:handle_es_search_errors, objects_list, filter) do
          raise error
        end
      end

      # Scenario: Returns fallback results when error occurs
      # Impact: Properly handles errors and returns data
      it 'returns fallback results when error occurs' do
        result = instance.send(:handle_es_search_errors, objects_list, filter) do
          raise error
        end

        expect(result).to eq(matched_records)
      end

      # Scenario: Handles nil @es_filter_obj gracefully (line 45)
      # Impact: Prevents nil pointer errors when es_filter_obj doesn't exist
      it 'does not set count when @es_filter_obj is nil' do
        instance.instance_variable_set(:@es_filter_obj, nil)

        # Should not raise error
        expect do
          instance.send(:handle_es_search_errors, objects_list, filter) do
            raise error
          end
        end.not_to raise_error
      end

      # Scenario: Returns matched records from fallback query
      # Impact: Ensures data is still returned despite ES error
      it 'returns matched_records from fallback query' do
        result = instance.send(:handle_es_search_errors, objects_list, filter) do
          raise error
        end

        expect(result).to eq(matched_records)
      end

      it 'calls log_search_error with exception for RequestTimedOutException' do
        expect(instance).to receive(:log_search_error).with(error)

        instance.send(:handle_es_search_errors, objects_list, filter) do
          raise error
        end
      end

      it 'calls log_search_error for SearchClient::Errors::RequestTimedOutException' do
        client_timeout_error = ::SearchClient::Errors::RequestTimedOutException.new('Client timeout')

        expect(instance).to receive(:log_search_error).with(client_timeout_error)

        instance.send(:handle_es_search_errors, objects_list, filter) do
          raise client_timeout_error
        end
      end

      it 'calls log_search_error for Circuitbox::ServiceFailureError' do
        error = StandardError.new('Service failure')
        error.set_backtrace(['fake_line.rb:1'])
        circuitbox_error = ::Circuitbox::ServiceFailureError.new('Service failure', error)

        expect(instance).to receive(:log_search_error).with(circuitbox_error)

        instance.send(:handle_es_search_errors, objects_list, filter) do
          raise circuitbox_error
        end
      end
    end
  end
end
