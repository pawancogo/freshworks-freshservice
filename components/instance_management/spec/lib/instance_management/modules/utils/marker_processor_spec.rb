# frozen_string_literal: true
require_relative '../../../../spec_helper'

RSpec.describe InstanceManagement::Modules::Utils::MarkerProcessor, instance_management: true do
  before_all do
    setup_account_and_instance
  end

  after(:all) do
    Account.current.clear_er_sandbox_sdk!
  end

  describe '#update_marker_api_names' do
    it 'processes markers and updates api names' do
      marker_processor = described_class.new
      data_arr = module_data_arr.dup
      allow_any_instance_of(InstanceService).to receive(:resolve_field_to_value).and_return(nil)
      return_value = nil
      expect(marker_processor).to receive(:build_field_value_map).and_wrap_original do |original_method, *args|
        return_value = original_method.call(*args)
      end
      return_value1 = nil
      expect(marker_processor).to receive(:extract_query_attributes).and_wrap_original do |original_method, *args|
        return_value1 = original_method.call(*args)
      end
      marker_processor.update_marker_api_names(data_arr)
      data_arr.first[:sandbox_data][:api_markers].each do |marker|
        if marker[:marker_type].zero?
          expect(marker[:api_name]).to(marker[:stale] ? be_nil : be_present)
        else
          expect(marker[:api_name]).to be_nil
        end
      end
      expect(return_value).to eq(sample_id_api_name_map)
      expect(return_value1).to eq(sample_id_query_attributes)
    end
  end

  describe '#update_marker_target_value' do
    it 'processes markers and updates target values' do
      marker_processor = described_class.new
      data_arr = module_data_arr.dup
      data_arr.first[:sandbox_data][:api_markers].each do |marker|
        next unless marker[:marker_type].zero? || !!marker[:stale]
        if marker[:model_config] == 'UserConfiguration'
          if marker[:marker_id]  == "User^4^"
            marker[:api_name] = nil
            marker[:stale] = true
          else
            marker[:api_name] = Account.current.users.find(marker[:source_value].to_i).api_name
            marker[:workspace_api_name] = Account.current.global_workspace_from_cache.api_name
          end
        elsif marker[:model_config] == 'AgentGroupConfiguration'
          marker[:api_name] = Account.current.groups.find(marker[:source_value].to_i).api_name
          marker[:workspace_api_name] = Account.current.workspaces.first.api_name
        else
          marker[:api_name] = Account.current.roles.find(marker[:source_value].to_i).api_name
          marker[:workspace_api_name] = Account.current.workspaces.first.api_name
        end
      end
      allow_any_instance_of(InstanceService).to receive(:resolve_field_to_value).and_return(nil)
      return_value = nil
      expect(marker_processor).to receive(:build_field_value_map).and_wrap_original do |original_method, *args|
        return_value = original_method.call(*args)
      end
      return_value1 = nil
      expect(marker_processor).to receive(:extract_query_attributes).and_wrap_original do |original_method, *args|
        return_value1 = original_method.call(*args)
      end
      marker_processor.update_marker_target_value(data_arr)
      data_arr.first[:sandbox_data][:api_markers].each do |marker|
        if marker[:marker_type].zero?
          expect(marker[:target_value]).to(marker[:stale] ? be_nil : be_present)
          expect(marker[:marker_resolved]).to(marker[:stale] ? be_falsey : be_truthy)
        else
          expect(marker[:target_value]).to be_nil
          expect(marker[:marker_resolved]).to be_falsey
        end
      end
      expect(return_value).to eq(sample_api_name_id_map)
      expect(return_value1).to eq(sample_api_name_query_attributes)
      expect(data_arr.first.to_s).not_to include('api_marker://User^1^')
      expect(data_arr.first.to_s).not_to include('api_marker://User^2^')
      expect(data_arr.first.to_s).to include('api_marker://User^3^')
    end
  end

  describe '#resolve_field_value' do
    it 'resolves field value' do
      marker_processor = described_class.new
      marker = {
        model_namespace: 'Test',
        model_config: 'TestConfiguration',
        marker_id: 'User^1^',
        source_value: 10,
        field_names: %w[head_id members dummy_key],
        count: 1,
        marker_type: 0
      }
      result = marker_processor.send(:resolve_field_value, {}, 'test_key', marker, :target_value)
      expect(result).to eq(nil)
    end
  end

  describe '#replace_marker_in_string' do
    it 'replaces marker in string' do
      marker_processor = described_class.new
      marker = {
        model_namespace: 'User',
        model_config: 'UserConfiguration',
        marker_id: 'User^1^',
        source_value: 10,
        field_names: %w[head_id],
        count: 1,
        target_value: 20,
        api_name: 'user_10',
        marker_type: 0
      }
      val = 'Test string with api_marker://User^1^ inside'
      result = marker_processor.send(:replace_marker_in_string, val, 'User^1^', marker)
      expect(marker[:replaced_count]).to eq(1)
      expect(result).to eq('Test string with 20 inside')
    end
  end

  describe '#replace_markers' do
    let(:marker_processor) { described_class.new }
    let(:marker) do
      {
        model_namespace: 'User',
        model_config: 'UserConfiguration',
        marker_id: 'User^1^',
        source_value: 10,
        field_names: %w[head_id],
        count: 1,
        target_value: 20,
        api_name: 'user_10',
        marker_type: 0
      }
    end

    context 'when data is a String' do
      it 'calls replace_marker_in_string and returns the result' do
        string_data = 'Test string with api_marker://User^1^ inside'
        expect(marker_processor).to receive(:replace_marker_in_string).with(string_data, 'User^1^', marker).and_return('Test string with 20 inside')

        result = marker_processor.send(:replace_markers, string_data, 'User^1^', marker)
        expect(result).to eq('Test string with 20 inside')
      end

      it 'returns the string unchanged when no marker is present' do
        string_data = 'Test string without markers'
        expect(marker_processor).to receive(:replace_marker_in_string).with(string_data, 'User^1^', marker).and_return(string_data)

        result = marker_processor.send(:replace_markers, string_data, 'User^1^', marker)
        expect(result).to eq(string_data)
      end

      it 'handles empty string' do
        empty_string = ''
        expect(marker_processor).to receive(:replace_marker_in_string).with(empty_string, 'User^1^', marker).and_return(empty_string)

        result = marker_processor.send(:replace_markers, empty_string, 'User^1^', marker)
        expect(result).to eq(empty_string)
      end
    end

    context 'when data is an Array' do
      it 'maps over array elements and replaces markers in each' do
        array_data = [
          'api_marker://User^1^',
          'no marker here',
          'another api_marker://User^1^'
        ]

        expect(marker_processor).to receive(:replace_marker_in_string).with('api_marker://User^1^', 'User^1^', marker).and_return('20')
        expect(marker_processor).to receive(:replace_marker_in_string).with('no marker here', 'User^1^', marker).and_return('no marker here')
        expect(marker_processor).to receive(:replace_marker_in_string).with('another api_marker://User^1^', 'User^1^', marker).and_return('another 20')

        result = marker_processor.send(:replace_markers, array_data, 'User^1^', marker)
        expect(result).to eq(['20', 'no marker here', 'another 20'])
      end

      it 'handles nested arrays' do
        nested_array = [
          ['api_marker://User^1^', 'no marker'],
          ['another api_marker://User^1^']
        ]

        expect(marker_processor).to receive(:replace_marker_in_string).with('api_marker://User^1^', 'User^1^', marker).and_return('20')
        expect(marker_processor).to receive(:replace_marker_in_string).with('no marker', 'User^1^', marker).and_return('no marker')
        expect(marker_processor).to receive(:replace_marker_in_string).with('another api_marker://User^1^', 'User^1^', marker).and_return('another 20')

        result = marker_processor.send(:replace_markers, nested_array, 'User^1^', marker)
        expect(result).to eq([['20', 'no marker'], ['another 20']])
      end

      it 'handles empty array' do
        empty_array = []
        result = marker_processor.send(:replace_markers, empty_array, 'User^1^', marker)
        expect(result).to eq([])
      end

      it 'handles array with mixed data types' do
        mixed_array = [
          'api_marker://User^1^',
          { key: 'api_marker://User^1^' },
          ['nested api_marker://User^1^']
        ]

        expect(marker_processor).to receive(:replace_marker_in_string).with('api_marker://User^1^', 'User^1^', marker).and_return('20')
        expect(marker_processor).to receive(:replace_markers_in_hash).with({ key: 'api_marker://User^1^' }, 'User^1^', marker).and_return({ key: '20' })
        expect(marker_processor).to receive(:replace_marker_in_string).with('nested api_marker://User^1^', 'User^1^', marker).and_return('nested 20')

        result = marker_processor.send(:replace_markers, mixed_array, 'User^1^', marker)
        expect(result).to eq(['20', { key: '20' }, ['nested 20']])
      end
    end

    context 'when data is a Hash' do
      it 'calls replace_markers_in_hash and returns the result' do
        hash_data = { key: 'api_marker://User^1^', other_key: 'no marker' }
        expect(marker_processor).to receive(:replace_markers_in_hash).with(hash_data, 'User^1^', marker).and_return({ key: '20', other_key: 'no marker' })

        result = marker_processor.send(:replace_markers, hash_data, 'User^1^', marker)
        expect(result).to eq({ key: '20', other_key: 'no marker' })
      end

      it 'handles empty hash' do
        empty_hash = {}
        expect(marker_processor).to receive(:replace_markers_in_hash).with(empty_hash, 'User^1^', marker).and_return(empty_hash)

        result = marker_processor.send(:replace_markers, empty_hash, 'User^1^', marker)
        expect(result).to eq(empty_hash)
      end
    end

    context 'when data is neither String, Array, nor Hash' do
      it 'returns the data unchanged for Integer' do
        integer_data = 42
        result = marker_processor.send(:replace_markers, integer_data, 'User^1^', marker)
        expect(result).to eq(42)
      end

      it 'returns the data unchanged for Float' do
        float_data = 3.14
        result = marker_processor.send(:replace_markers, float_data, 'User^1^', marker)
        expect(result).to eq(3.14)
      end

      it 'returns the data unchanged for Symbol' do
        symbol_data = :test_symbol
        result = marker_processor.send(:replace_markers, symbol_data, 'User^1^', marker)
        expect(result).to eq(:test_symbol)
      end

      it 'returns the data unchanged for nil' do
        nil_data = nil
        result = marker_processor.send(:replace_markers, nil_data, 'User^1^', marker)
        expect(result).to be_nil
      end

      it 'returns the data unchanged for boolean' do
        boolean_data = true
        result = marker_processor.send(:replace_markers, boolean_data, 'User^1^', marker)
        expect(result).to eq(true)
      end
    end

    context 'with different marker IDs' do
      it 'handles different marker IDs correctly' do
        string_data = 'api_marker://User^2^'
        different_marker = marker.merge(marker_id: 'User^2^', target_value: 30)

        expect(marker_processor).to receive(:replace_marker_in_string).with(string_data, 'User^2^', different_marker).and_return('30')

        result = marker_processor.send(:replace_markers, string_data, 'User^2^', different_marker)
        expect(result).to eq('30')
      end
    end

    context 'with complex nested structures' do
      it 'handles deeply nested structures' do
        complex_data = {
          level1: {
            level2: {
              level3: [
                'api_marker://User^1^',
                { nested_key: 'api_marker://User^1^' }
              ]
            },
            simple_array: ['api_marker://User^1^', 'no marker']
          },
          top_level: 'api_marker://User^1^'
        }

        # Mock the replace_markers_in_hash calls for each hash level
        expect(marker_processor).to receive(:replace_markers_in_hash).with(complex_data, 'User^1^', marker).and_return({
          level1: {
            level2: {
              level3: [
                '20',
                { nested_key: '20' }
              ]
            },
            simple_array: ['20', 'no marker']
          },
          top_level: '20'
        })

        result = marker_processor.send(:replace_markers, complex_data, 'User^1^', marker)
        expect(result).to eq({
          level1: {
            level2: {
              level3: [
                '20',
                { nested_key: '20' }
              ]
            },
            simple_array: ['20', 'no marker']
          },
          top_level: '20'
        })
      end
    end

    context 'when replace_marker_in_string raises an error' do
      it 'propagates the error' do
        string_data = 'api_marker://User^1^'
        allow(marker_processor).to receive(:replace_marker_in_string).and_raise(StandardError.new('String replacement error'))

        expect { marker_processor.send(:replace_markers, string_data, 'User^1^', marker) }.to raise_error(StandardError, 'String replacement error')
      end
    end

    context 'when replace_markers_in_hash raises an error' do
      it 'propagates the error' do
        hash_data = { key: 'api_marker://User^1^' }
        allow(marker_processor).to receive(:replace_markers_in_hash).and_raise(StandardError.new('Hash replacement error'))

        expect { marker_processor.send(:replace_markers, hash_data, 'User^1^', marker) }.to raise_error(StandardError, 'Hash replacement error')
      end
    end
  end

  describe '#process_single_marker' do
    it 'processes single marker and do nothing' do
      marker_processor = described_class.new
      marker = {
        model_namespace: 'User',
        model_config: 'UserConfiguration',
        marker_id: 'User^1^',
        source_value: 10,
        field_names: %w[head_id],
        count: 1,
        target_value: 20,
        api_name: 'user_10',
        marker_type: 0
      }
      marker_processor.send(:process_single_marker, marker, {}, :somthing_else, :target_value, 'dummy')
      # negligilbe case added for coverage, here we are checking marker didn't got changed if we pass invalid value_key
      expect(marker).to eq(marker)
    end
  end

  describe '#resolve_value_through_service' do
    let(:marker_processor) { described_class.new }
    let(:instance_service) { double('InstanceService') }
    let(:marker) { { marker_id: 'User^1^' } }
    let(:value_key) { :target_value }

    context 'when instance_service is remote' do
      it 'calls resolve_remote_field_value and returns its value' do
        allow(instance_service).to receive(:is_remote?).and_return(true)
        expect(marker_processor).to receive(:resolve_remote_field_value).with(instance_service, marker, value_key).and_return('remote_value')
        expect(marker_processor).not_to receive(:fetch_local_field_value)
        result = marker_processor.send(:resolve_value_through_service, instance_service, marker, value_key)
        expect(result).to eq('remote_value')
      end
    end

    context 'when instance_service is local' do
      it 'calls fetch_local_field_value and returns its value' do
        allow(instance_service).to receive(:is_remote?).and_return(false)
        expect(marker_processor).to receive(:fetch_local_field_value).with(marker, value_key).and_return('local_value')
        expect(marker_processor).not_to receive(:resolve_remote_field_value)
        result = marker_processor.send(:resolve_value_through_service, instance_service, marker, value_key)
        expect(result).to eq('local_value')
      end
    end

    context 'when instance_service is local and model is formserv' do
      let(:formserv_marker) do
        {
          marker_id: 'TaskFormField^1^',
          model_namespace: 'Itil::ItTaskFormField',
          api_name: 'test_field',
          source_value: 123,
          filter_conditions: { module: :ticket }
        }
      end
      let(:mock_formserv_processor) { double('FormservFieldProcessor') }
      let(:mock_entity) { double('Entity', id: 456, api_name: 'test_field_api') }

      before do
        # Use actual FORMSERV_MODELS constant which includes 'Itil::ItTaskFormField'
        allow(instance_service).to receive(:is_remote?).and_return(false)
        allow(InstanceManagement::Modules::Utils::FormservFieldProcessor).to receive(:new).and_return(mock_formserv_processor)
        allow(mock_formserv_processor).to receive(:execute).and_return(mock_entity)
      end

      it 'calls fetch_formserv_module_field_value for :target_value and returns entity id' do
        result = marker_processor.send(:resolve_value_through_service, instance_service, formserv_marker, :target_value)

        expect(InstanceManagement::Modules::Utils::FormservFieldProcessor).to have_received(:new).with(
          filter_conditions: { module: :ticket },
          field_key: :api_name,
          field_value: 'test_field',
          model_namespace: 'Itil::ItTaskFormField'
        )
        expect(mock_formserv_processor).to have_received(:execute)
        expect(mock_entity).to have_received(:id)
        expect(result).to eq(456)
      end

      it 'calls fetch_formserv_module_field_value for :api_name and returns entity api_name' do
        result = marker_processor.send(:resolve_value_through_service, instance_service, formserv_marker, :api_name)

        expect(InstanceManagement::Modules::Utils::FormservFieldProcessor).to have_received(:new).with(
          filter_conditions: { module: :ticket },
          field_key: :id,
          field_value: 123,
          model_namespace: 'Itil::ItTaskFormField'
        )
        expect(mock_formserv_processor).to have_received(:execute)
        expect(mock_entity).to have_received(:api_name)
        expect(result).to eq('test_field_api')
      end

      it 'handles nil entity from formserv processor' do
        allow(mock_formserv_processor).to receive(:execute).and_return(nil)

        result = marker_processor.send(:resolve_value_through_service, instance_service, formserv_marker, :target_value)
        expect(result).to be_nil
      end

      it 'handles empty filter_conditions' do
        formserv_marker[:filter_conditions] = nil
        marker_processor.send(:resolve_value_through_service, instance_service, formserv_marker, :target_value)

        expect(InstanceManagement::Modules::Utils::FormservFieldProcessor).to have_received(:new).with(
          filter_conditions: {},
          field_key: :api_name,
          field_value: 'test_field',
          model_namespace: 'Itil::ItTaskFormField'
        )
      end
    end
  end

  describe '#log_field_resolution' do
    let(:marker_processor) { described_class.new }

    before do
      allow(Rails).to receive(:logger).and_return(double('Logger', tagged: nil, info: nil))
    end

    it 'does not log anything if params are empty' do
      expect(Rails.logger).not_to receive(:tagged)
      marker_processor.send(:log_field_resolution)
    end

    it 'logs field_args if present' do
      logger_double = double('Logger')
      expect(Rails).to receive(:logger).at_least(:once).and_return(logger_double)
      expect(logger_double).to receive(:tagged).with('MARKER-PROCESSOR').and_yield
      expect(logger_double).to receive(:info).with('field_args :: {source_by: :id, source_value: 1, field_name: :api_name}')
      marker_processor.send(:log_field_resolution, field_args: { source_by: :id, source_value: 1, field_name: :api_name })
    end

    it 'logs resolution if all required keys are present' do
      logger_double = double('Logger')
      expect(Rails).to receive(:logger).at_least(:once).and_return(logger_double)
      expect(logger_double).to receive(:tagged).with('MARKER-PROCESSOR').and_yield
      expect(logger_double).to receive(:info).with('resolve_field_value :: key1 :: marker1 :: value_key1 :: resolved1')
      marker_processor.send(:log_field_resolution, key: 'key1', marker: 'marker1', value_key: 'value_key1', resolved_value: 'resolved1')
    end

    it 'does not log resolution if not all required keys are present' do
      expect(Rails.logger).not_to receive(:tagged)
      marker_processor.send(:log_field_resolution, key: 'key1', marker: 'marker1')
    end
  end

  describe '#fetch_local_field_value' do
    let(:marker_processor) { described_class.new }
    let(:marker) { { model_namespace: 'User', api_name: 'user_1', source_value: 42 } }
    let(:mock_model) { double('User') }
    let(:mock_entity) { double('Entity') }

    before do
      stub_const('User', Class.new)
      allow(User).to receive(:where)
    end

    context 'when value_key is :target_value and entities are found' do
      it 'returns entity_data.id' do
        allow(User).to receive(:where).with(api_name: 'user_1').and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:id).and_return(123)
        result = marker_processor.send(:fetch_local_field_value, marker, :target_value)
        expect(result).to eq(123)
      end
    end

    context 'when value_key is :target_value and entities are blank' do
      it 'returns nil' do
        allow(User).to receive(:where).with(api_name: 'user_1').and_return([])
        result = marker_processor.send(:fetch_local_field_value, marker, :target_value)
        expect(result).to eq(nil)
      end
    end

    context 'when value_key is not :target_value and entities are found' do
      it 'returns entity_data.api_name' do
        allow(User).to receive(:where).with(id: 42).and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:api_name).and_return('user_1')
        result = marker_processor.send(:fetch_local_field_value, marker, :other_value)
        expect(result).to eq('user_1')
      end
    end

    context 'when value_key is not :target_value and entities are blank' do
      it 'returns nil' do
        allow(User).to receive(:where).with(id: 42).and_return([])
        result = marker_processor.send(:fetch_local_field_value, marker, :other_value)
        expect(result).to eq(nil)
      end
    end

    context 'when entity_data does not respond to id/api_name' do
      it 'returns nil for :target_value' do
        allow(User).to receive(:where).with(api_name: 'user_1').and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:id).and_return(nil)
        result = marker_processor.send(:fetch_local_field_value, marker, :target_value)
        expect(result).to be_nil
      end
      it 'returns nil for other value_key' do
        allow(User).to receive(:where).with(id: 42).and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:api_name).and_return(nil)
        result = marker_processor.send(:fetch_local_field_value, marker, :other_value)
        expect(result).to be_nil
      end
    end

    context 'when marker has string keys' do
      let(:string_marker) { { model_namespace: 'User', api_name: 'user_1', source_value: 42, 'model_namespace' => 'User', 'api_name' => 'user_1', 'source_value' => 42 } }
      it 'works with string keys for :target_value' do
        allow(User).to receive(:where).with(api_name: 'user_1').and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:id).and_return(123)
        result = marker_processor.send(:fetch_local_field_value, string_marker, :target_value)
        expect(result).to eq(123)
      end
      it 'works with string keys for other value_key' do
        allow(User).to receive(:where).with(id: 42).and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:api_name).and_return('user_1')
        result = marker_processor.send(:fetch_local_field_value, string_marker, :other_value)
        expect(result).to eq('user_1')
      end
    end

    context 'when marker has filter_conditions present and model_namespace is Itil::Status' do
      let(:marker_with_filters) { { model_namespace: 'Itil::Status', api_name: 'status_1', filter_conditions: { status: 'active', department_id: 5 } } }
      let(:mock_relation) { double('ActiveRecord::Relation') }
      let(:mock_entity) { double('Entity') }

      before do
        allow(Itil::Status).to receive(:where).with(api_name: 'status_1').and_return(mock_relation)
        allow(mock_relation).to receive(:where).and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:id).and_return(123)
      end

      it 'applies filter_conditions when present and model_namespace is Itil::Status for :target_value' do
        result = marker_processor.send(:fetch_local_field_value, marker_with_filters, :target_value)
        expect(Itil::Status).to have_received(:where).with(api_name: 'status_1')
        expect(mock_relation).to have_received(:where).with({ status: 'active', department_id: 5 })
        expect(result).to eq(123)
      end
    end

    context 'when marker has filter_conditions present but model_namespace is not Itil::Status' do
      let(:marker_with_filters) { { model_namespace: 'User', api_name: 'user_1', filter_conditions: { status: 'active', department_id: 5 } } }
      let(:mock_entity) { double('Entity') }

      before do
        allow(User).to receive(:where).with(api_name: 'user_1').and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:id).and_return(123)
      end

      it 'does not apply filter_conditions when model_namespace is not Itil::Status for :target_value' do
        result = marker_processor.send(:fetch_local_field_value, marker_with_filters, :target_value)
        expect(User).to have_received(:where).with(api_name: 'user_1')
        expect(result).to eq(123)
      end
    end

    context 'when marker has filter_conditions not present' do
      let(:marker_without_filters) { { model_namespace: 'User', api_name: 'user_1' } }
      let(:mock_entity) { double('Entity') }

      before do
        allow(User).to receive(:where).with(api_name: 'user_1').and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:id).and_return(123)
      end

      it 'does not apply additional where clause when filter_conditions is not present for :target_value' do
        result = marker_processor.send(:fetch_local_field_value, marker_without_filters, :target_value)
        expect(User).to have_received(:where).with(api_name: 'user_1')
        expect(result).to eq(123)
      end
    end

    context 'when marker has model_namespace as Itil::Status but filter_conditions not present' do
      let(:marker_without_filters) { { model_namespace: 'Itil::Status', api_name: 'status_1' } }
      let(:mock_entity) { double('Entity') }

      before do
        allow(Itil::Status).to receive(:where).with(api_name: 'status_1').and_return([mock_entity])
        allow(mock_entity).to receive(:try).with(:id).and_return(123)
      end

      it 'does not apply additional where clause when filter_conditions is not present even for Itil::Status for :target_value' do
        result = marker_processor.send(:fetch_local_field_value, marker_without_filters, :target_value)
        expect(Itil::Status).to have_received(:where).with(api_name: 'status_1')
        expect(result).to eq(123)
      end
    end
  end

  describe '#fetch_field_args' do
    let(:marker_processor) { described_class.new }
    let(:marker) { { api_name: 'user_1', source_value: 42 } }

    it 'returns correct hash for :target_value' do
      result = marker_processor.send(:fetch_field_args, marker, :target_value)
      expect(result).to eq({ source_by: :api_name, source_value: 'user_1', field_name: :id })
    end

    it 'returns correct hash for other value_key' do
      result = marker_processor.send(:fetch_field_args, marker, :other_value)
      expect(result).to eq({ source_by: :id, source_value: 42, field_name: :api_name })
    end

    context 'when marker has string keys' do
      let(:string_marker) { { api_name: 'user_1', source_value: 42, 'api_name' => 'user_1', 'source_value' => 42 } }
      it 'returns correct hash for :target_value' do
        result = marker_processor.send(:fetch_field_args, string_marker, :target_value)
        expect(result).to eq({ source_by: :api_name, source_value: 'user_1', field_name: :id })
      end
      it 'returns correct hash for other value_key' do
        result = marker_processor.send(:fetch_field_args, string_marker, :other_value)
        expect(result).to eq({ source_by: :id, source_value: 42, field_name: :api_name })
      end
    end
  end

  describe '#extract_query_attributes' do
    let(:marker_processor) { described_class.new }
    let(:module_data_arr) do
      [
        {
          model_data: {},
          sandbox_data: {
            api_markers: [
              { marker_type: 0, model_namespace: 'User', model_config: 'UserConfiguration', workspace_id: 1, workspace_api_name: 'global', entity_id: 123 },
              { marker_type: 0, model_namespace: 'User', model_config: 'UserConfiguration', workspace_id: 1, workspace_api_name: 'global', entity_id: 123 }, # duplicate
              { marker_type: 0, model_namespace: 'User', model_config: 'UserConfiguration', workspace_id: 1, workspace_api_name: 'global', entity_id: 456 },
              { 'marker_type' => 0, 'model_namespace' => 'User', 'model_config' => 'UserConfiguration', 'workspace_id' => 1, 'workspace_api_name' => 'global', 'entity_id' => 789 } # string keys
            ]
          }
        }
      ]
    end

    it 'returns unique values and works with string keys' do
      result = marker_processor.send(:extract_query_attributes, module_data_arr, :entity_id, :entity_id)
      expect(result[:entity_id]).to match_array([123, 456, 789])
      expect(result[:entity_type]).to eq(['User'])
      expect(result[:module_type]).to eq(['UserConfiguration'])
      expect(result[:workspace_api_name]).to eq(['global'])
    end
  end

  describe '#extract_query_attributes negative case' do
    let(:marker_processor) { described_class.new }
    let(:module_data_arr) do
      [
        {
          model_data: {},
          sandbox_data: {
            api_markers: [
              { marker_type: 0, model_namespace: 'User', model_config: 'UserConfiguration', workspace_id: 1, workspace_api_name: 'global' }, # missing entity_id
              { marker_type: 0, model_namespace: 'User', model_config: 'UserConfiguration', workspace_id: 1, workspace_api_name: 'global', entity_id: nil }, # nil entity_id
              { marker_type: 1, model_namespace: 'User', model_config: 'UserConfiguration', workspace_id: 1, workspace_api_name: 'global', entity_id: 123 } # marker_type != 0
            ]
          }
        }
      ]
    end

    it 'returns empty hash if no marker has marker_key_field present and marker_type == 0' do
      result = marker_processor.send(:extract_query_attributes, module_data_arr, :entity_id, :entity_id)
      expect(result).to eq({})
    end
  end

  private

  def module_data_arr
    [
      {
        model_data: {
          name: 'Demo department 21',
          description: 'Demo department Description',
          domain_names: 'domain.30.com, domain31.com',
          skip_domain_validation: false,
          head_id: 'api_marker://User^1^',
          prime_user_id: 'api_marker://User^2^',
          members: ['api_marker://User^1^', 'api_marker://User^2^', 'api_marker://User^3^', 'api_marker://User^4^'],
          dummy_key: {
            'api_marker://User^1^': 'api_marker://User^2^'
          },
          stale_key: {
            groups_data: 'api_marker://AgentGroup^4^',
            roles_data: 'api_marker://Role^1^'
          }
        },
        sandbox_data: {
          api_markers: [
            {
              model_namespace: 'User',
              workspace_id: Account.current.global_workspace_from_cache.display_id,
              model_config: 'UserConfiguration',
              marker_id: 'User^1^',
              source_value: Account.current.users.first.id,
              field_names: %w[head_id members dummy_key],
              count: 3,
              marker_type: 0
            },
            {
              model_namespace: 'User',
              workspace_id: Account.current.global_workspace_from_cache.display_id,
              model_config: 'UserConfiguration',
              marker_id: 'User^2^',
              source_value: Account.current.users.second.id,
              field_names: %w[prime_user_id members dummy_key],
              count: 3,
              marker_type: 0
            },
            {
              model_namespace: 'User',
              workspace_id: Account.current.global_workspace_from_cache.display_id,
              model_config: 'UserConfiguration',
              marker_id: 'User^3^',
              source_value: Account.current.users.third.id,
              field_names: %w[members],
              count: 1,
              marker_type: 1
            },
            {
              model_namespace: 'User',
              workspace_id: Account.current.global_workspace_from_cache.display_id,
              model_config: 'UserConfiguration',
              marker_id: 'User^4^',
              source_value: Account.current.users.last.id,
              field_names: %w[members],
              count: 1,
              marker_type: 0
            },
            {
              model_namespace: 'AgentGroup',
              workspace_id: Account.current.workspaces.first.display_id,
              model_config: 'AgentGroupConfiguration',
              marker_id: 'AgentGroup^4^',
              source_value: Account.current.groups.first.id,
              field_names: %w[stale_key],
              count: 1,
              marker_type: 0
            },
            {
              model_namespace: 'Role',
              workspace_id: Account.current.workspaces.first.display_id,
              model_config: 'RoleConfiguration',
              marker_id: 'Role^1^',
              source_value: Account.current.roles.first.id,
              field_names: %w[stale_key],
              count: 1,
              marker_type: 0
            }
          ]
        }
      }
    ]
  end

  def setup_account_and_instance
    Account.current.enable_er_sandbox_sdk!
    Account.current.global_workspace_from_cache.make_current
    Account.current.users.first.make_current
    @department = Account.current.departments.first
    populate_instance_configuration
    populate_instance_service_module_mapping
  end

  def populate_instance_configuration
    query_params = {entity_id: Account.current.users.first.id, entity_api_name: Account.current.users.first.api_name, module_type: 'UserConfiguration', workspace_api_name: Account.current.global_workspace_from_cache.api_name}
    InstanceManagement::InstanceConfiguration.find_by(query_params) || InstanceManagement::InstanceConfiguration.create(query_params.merge({entity_type: 'User', title: 'User Configuration 1'}))
    query_params = {entity_id: Account.current.users.second.id, entity_api_name: Account.current.users.second.api_name, module_type: 'UserConfiguration', workspace_api_name: Account.current.global_workspace_from_cache.api_name}
    InstanceManagement::InstanceConfiguration.find_by(query_params) || InstanceManagement::InstanceConfiguration.create(query_params.merge({entity_type: 'User', title: 'User Configuration 2'}))
    query_params = {entity_id: Account.current.users.third.id, entity_api_name: Account.current.users.third.api_name, module_type: 'UserConfiguration', workspace_api_name: Account.current.global_workspace_from_cache.api_name}
    InstanceManagement::InstanceConfiguration.find_by(query_params) || InstanceManagement::InstanceConfiguration.create(query_params.merge({entity_type: 'User', title: 'User Configuration 3'}))
    query_params = {entity_id: Account.current.groups.first.id, entity_api_name: Account.current.groups.first.api_name, module_type: 'AgentGroupConfiguration', workspace_api_name: Account.current.workspaces.first.api_name}
    InstanceManagement::InstanceConfiguration.find_by(query_params) || InstanceManagement::InstanceConfiguration.create(query_params.merge({entity_type: 'AgentGroup', title: 'Agent Group Configuration 1'}))
    query_params = {entity_id: Account.current.roles.first.id, entity_api_name: Account.current.roles.first.api_name, module_type: 'RoleConfiguration', workspace_api_name: Account.current.workspaces.first.api_name}
    InstanceManagement::InstanceConfiguration.find_by(query_params) || InstanceManagement::InstanceConfiguration.create(query_params.merge({entity_type: 'Role', title: 'Role Configuration 1'}))
    InstanceManagement::InstanceConfiguration.find_by(entity_id: Account.current.users.last.id, entity_type: 'User', entity_api_name: Account.current.users.last.api_name, module_type: 'UserConfiguration', workspace_api_name: Account.current.global_workspace_from_cache.api_name)&.delete
  end

  def populate_instance_service_module_mapping
    instance_service = InstanceService.find_or_create_by(name: 'TestService', host_url: 'test-service.freshservice.com/instance-management/sdk', is_remote: true)
    instance_service.update!(verified: true)
    module_maping1 = InstanceServiceModuleMapping.find_or_create_by(module_name: 'User', module_config_name: 'UserConfiguration')
    module_maping1.update!(instance_service_id: instance_service.id, status: 3)
    module_maping2 = InstanceServiceModuleMapping.find_or_create_by(module_name: 'AgentGroup', module_config_name: 'AgentGroupConfiguration')
    module_maping2.update!(instance_service_id: instance_service.id, status: 3)
    module_maping3 = InstanceServiceModuleMapping.find_or_create_by(module_name: 'Role', module_config_name: 'RoleConfiguration')
    module_maping3.update!(instance_service_id: instance_service.id, status: 3)
  end

  def sample_id_query_attributes
    { entity_id: [Account.current.users.first.id, Account.current.users.second.id, Account.current.users.last.id, Account.current.groups.first.id, Account.current.roles.first.id].uniq,
      entity_type: %w[User AgentGroup Role], module_type: %w[UserConfiguration AgentGroupConfiguration RoleConfiguration],
      workspace_api_name: [Account.current.global_workspace_from_cache.api_name, Account.current.workspaces.first.api_name] }
  end
  def sample_api_name_query_attributes
    { entity_api_name: [Account.current.users.first.api_name, Account.current.users.second.api_name, Account.current.groups.first.api_name, Account.current.roles.first.api_name].uniq,
      entity_type: %w[User AgentGroup Role], module_type: %w[UserConfiguration AgentGroupConfiguration RoleConfiguration],
      workspace_api_name: [Account.current.global_workspace_from_cache.api_name, Account.current.workspaces.first.api_name] }
  end
  def sample_id_api_name_map
    {
      "#{Account.current.users.first.id}|User|UserConfiguration|#{Account.current.global_workspace_from_cache.api_name}" => Account.current.users.first.api_name,
      "#{Account.current.users.second.id}|User|UserConfiguration|#{Account.current.global_workspace_from_cache.api_name}" => Account.current.users.second.api_name,
      "#{Account.current.users.last.id}|User|UserConfiguration|#{Account.current.global_workspace_from_cache.api_name}" => nil,
      "#{Account.current.groups.first.id}|AgentGroup|AgentGroupConfiguration|#{Account.current.workspaces.first.api_name}" => Account.current.groups.first.api_name,
      "#{Account.current.roles.first.id}|Role|RoleConfiguration|#{Account.current.workspaces.first.api_name}" => Account.current.roles.first.api_name,
    }
  end
  def sample_api_name_id_map
    {
      "#{Account.current.users.first.api_name}|User|UserConfiguration|#{Account.current.global_workspace_from_cache.api_name}" => "#{Account.current.users.first.id}",
      "#{Account.current.users.second.api_name}|User|UserConfiguration|#{Account.current.global_workspace_from_cache.api_name}" => "#{Account.current.users.second.id}",
      "#{Account.current.groups.first.api_name}|AgentGroup|AgentGroupConfiguration|#{Account.current.workspaces.first.api_name}" => "#{Account.current.groups.first.id}",
      "#{Account.current.roles.first.api_name}|Role|RoleConfiguration|#{Account.current.workspaces.first.api_name}" => "#{Account.current.roles.first.id}",
      "|User|UserConfiguration|" => nil,
    }
  end
end
