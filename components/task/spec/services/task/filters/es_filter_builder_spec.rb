# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Task::Filters::EsFilterBuilder, type: :service do
  let(:account) { @account }
  let(:user) { @agent }
  let(:workspace) { Workspace.primary_workspace }
  let(:group) { @group }

  before do
    allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
  end

  describe '#initialize' do
    context 'with minimal parameters' do
      let(:builder) { described_class.new(filter_name: 'my_tasks') }

      it 'initializes with default values' do
        expect(builder.filter_name).to eq('my_tasks')
        expect(builder.query_params).to be_a(Hash)
        expect(builder.query_params[:filter_name]).to eq('my_tasks')
        expect(builder.params).to eq({})
        expect(builder.request_id).to be_nil
      end
    end

    context 'with custom parameters' do
      let(:params) do
        {
          page: 2,
          per_page: 50,
          wf_order: 'due_date',
          wf_order_type: 'asc',
          owner_id: user.id,
          workspace_id: workspace.display_id
        }
      end
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'stores params and builds query_params' do
        expect(builder.filter_name).to eq('my_tasks')
        expect(builder.params).to eq(params)
        expect(builder.query_params[:filter_name]).to eq('my_tasks')
      end
    end

    context 'with request_id' do
      let(:builder) { described_class.new(filter_name: 'my_tasks', request_id: 'req-123') }

      it 'stores request_id' do
        expect(builder.request_id).to eq('req-123')
      end
    end
  end

  describe '#build_execution_params' do
    context 'with default filter' do
      let(:builder) { described_class.new(filter_name: 'my_tasks') }

      it 'constructs execution params with defaults' do
        execution_params = builder.build_execution_params

        expect(execution_params[:filter_name]).to eq('my_tasks')
        expect(execution_params[:data_hash]).to be_present
        expect(execution_params[:page]).to eq(ApiSearchConstants::DEFAULT_PAGE)
        expect(execution_params[:per_page]).to eq(ApiSearchConstants::MAX_ITEMS_PER_PAGE)
        expect(execution_params[:wf_order]).to eq(ApiSearchConstants::SORT_BY)
        expect(execution_params[:wf_order_type]).to eq(ApiSearchConstants::SORT_DIRECTION)
        expect(execution_params[:search_preload_models]).to include(:owner, :group, :taskable)
        expect(execution_params[:blueprint_includes]).to include(:assigned_to, :parent_id)
      end
    end

    context 'with custom pagination and sorting' do
      let(:params) do
        {
          page: 3,
          per_page: 25,
          wf_order: 'due_date',
          wf_order_type: 'asc'
        }
      end
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'uses provided pagination and sorting values' do
        execution_params = builder.build_execution_params

        expect(execution_params[:page]).to eq(3)
        expect(execution_params[:per_page]).to eq(25)
        expect(execution_params[:wf_order]).to eq('due_date')
        expect(execution_params[:wf_order_type]).to eq('asc')
      end
    end

    context 'with custom data_hash' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => %w(2 3) }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'uses provided data_hash' do
        execution_params = builder.build_execution_params

        expect(execution_params[:data_hash]).to eq(custom_conditions)
      end
    end

    context 'with data_hash as JSON string' do
      let(:custom_conditions_json) do
        '[{"condition":"taskable_type","operator":"is_in","value":["0"]},{"condition":"status","operator":"is_in","value":["2","3"]}]'
      end
      let(:params) { { data_hash: custom_conditions_json } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'parses JSON string and uses it' do
        execution_params = builder.build_execution_params

        expect(execution_params[:data_hash]).to be_an(Array)
        expect(execution_params[:data_hash].first['condition']).to eq('taskable_type')
      end
    end
  end

  describe '#query' do
    let(:builder) { described_class.new(filter_name: 'my_tasks') }
    let(:mock_es_filter) { instance_double(Filter::TaskEsFilter) }
    let(:fql_query_result) { { query: 'test_query' } }

    before do
      allow(Filter::TaskEsFilter).to receive(:new).and_return(mock_es_filter)
      allow(mock_es_filter).to receive(:fql_query).and_return(fql_query_result)
    end

    it 'returns fql_query from TaskEsFilter' do
      result = builder.query

      expect(result).to eq(fql_query_result)
      expect(Filter::TaskEsFilter).to have_received(:new).with(
        builder.query_params,
        builder.parent_module_name,
        builder.request_id
      )
      expect(mock_es_filter).to have_received(:fql_query)
    end
  end

  describe '#determine_preload_models' do
    context 'with personalised columns including assigned_to' do
      let(:params) { { personalised_columns: [:assigned_to, :status] } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'includes owner and group associations' do
        execution_params = builder.build_execution_params

        expect(execution_params[:search_preload_models]).to include(:owner, :group)
      end
    end

    context 'with personalised columns including parent_id' do
      let(:params) { { personalised_columns: [:parent_id, :status] } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'includes taskable association' do
        execution_params = builder.build_execution_params

        expect(execution_params[:search_preload_models]).to include(:taskable)
      end
    end

    context 'with personalised columns including both assigned_to and parent_id' do
      let(:params) { { personalised_columns: [:assigned_to, :parent_id] } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'includes owner, group, and taskable associations' do
        execution_params = builder.build_execution_params

        expect(execution_params[:search_preload_models]).to include(:owner, :group, :taskable)
      end
    end

    context 'with custom field data conditions' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'itil_task_field_data.custom_field_1', 'operator' => 'is_in', 'value' => ['value1'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'includes flexifield_0 association' do
        execution_params = builder.build_execution_params

        expect(execution_params[:search_preload_models]).to include(:flexifield_0) # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      end
    end

    context 'with multiple custom field conditions' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'itil_task_field_data.gf_number01', 'operator' => 'is_in', 'value' => ['opt1'] },
          { 'condition' => 'itil_task_field_data.ff_text_2', 'operator' => 'is', 'value' => 'text' },
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['2'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'includes flexifield_0 only once' do
        execution_params = builder.build_execution_params

        expect(execution_params[:search_preload_models].count(:flexifield_0)).to eq(1) # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      end
    end

    context 'with personalised columns and custom field data' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'itil_task_field_data.custom_field_1', 'operator' => 'is_in', 'value' => ['value1'] }
        ]
      end
      let(:params) { { personalised_columns: [:assigned_to], data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'includes both personalised and custom field associations' do
        execution_params = builder.build_execution_params

        expect(execution_params[:search_preload_models]).to include(:owner, :group, :flexifield_0) # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      end
    end

    context 'without custom field data requirements' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['2'] },
          { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => [user.id] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'does not include flexifield_0 association' do
        execution_params = builder.build_execution_params

        expect(execution_params[:search_preload_models]).not_to include(:flexifield_0) # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      end
    end

    context 'without personalised columns' do
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: {}) }

      it 'includes only default associations' do
        execution_params = builder.build_execution_params

        expect(execution_params[:search_preload_models]).to eq([:owner, :group, :taskable])
      end
    end

    context 'ensures uniqueness of associations' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'itil_task_field_data.custom_field_1', 'operator' => 'is_in', 'value' => ['value1'] }
        ]
      end
      let(:params) { { personalised_columns: [:assigned_to], data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'removes duplicate associations with uniq' do
        execution_params = builder.build_execution_params

        # Check no duplicates
        expect(execution_params[:search_preload_models].size).to eq(execution_params[:search_preload_models].uniq.size)
      end
    end
  end

  describe '#needs_custom_field_data?' do
    context 'when data_hash is not present' do
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: {}) }

      it 'returns false' do
        result = builder.send(:needs_custom_field_data?)

        expect(result).to be false
      end
    end

    context 'when data_hash is present but empty' do
      let(:params) { { data_hash: [] } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns false' do
        result = builder.send(:needs_custom_field_data?)

        expect(result).to be false
      end
    end

    context 'when conditions include itil_task_field_data prefix' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'itil_task_field_data.gf_number01', 'operator' => 'is_in', 'value' => ['opt1'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns true' do
        result = builder.send(:needs_custom_field_data?)

        expect(result).to be true
      end
    end

    context 'when conditions include multiple itil_task_field_data fields' do
      let(:custom_conditions) do
        [
          { 'condition' => 'itil_task_field_data.gf_number01', 'operator' => 'is_in', 'value' => ['opt1'] },
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'itil_task_field_data.ff_text_2', 'operator' => 'is', 'value' => 'text' },
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['2'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns true when any condition starts with itil_task_field_data' do
        result = builder.send(:needs_custom_field_data?)

        expect(result).to be true
      end
    end

    context 'when conditions do not include itil_task_field_data prefix' do
      let(:custom_conditions) do
        [
          { 'condition' => 'status', 'operator' => 'is_in', 'value' => ['2'] },
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'owner_id', 'operator' => 'is_in', 'value' => ['123'] },
          { 'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => ['1'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns false' do
        result = builder.send(:needs_custom_field_data?)

        expect(result).to be false
      end
    end

    context 'when condition is nil' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => nil, 'operator' => 'is_in', 'value' => ['2'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns false without error' do
        result = builder.send(:needs_custom_field_data?)

        expect(result).to be false
      end
    end

    context 'when data_hash is a JSON string' do
      let(:custom_conditions_json) do
        '[{"condition":"taskable_type","operator":"is_in","value":["0"]},{"condition":"itil_task_field_data.gf_number01","operator":"is_in","value":["opt1"]}]'
      end
      let(:params) { { data_hash: custom_conditions_json } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'parses JSON and returns true when custom field data is present' do
        result = builder.send(:needs_custom_field_data?)

        expect(result).to be true
      end
    end

    context 'when data_hash contains similar but not exact prefix' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'task_field_data.custom_1', 'operator' => 'is_in', 'value' => ['opt1'] },
          { 'condition' => 'itil_task.some_field', 'operator' => 'is_in', 'value' => ['opt1'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns false for non-exact prefix matches' do
        result = builder.send(:needs_custom_field_data?)

        expect(result).to be false
      end
    end
  end

  describe 'ESM mode integration' do
    before do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
    end

    let(:builder) { described_class.new(filter_name: 'my_tasks') }

    it 'uses ESM default filters' do
      execution_params = builder.build_execution_params
      data_hash = execution_params[:data_hash]

      # ESM filters should include workspace conditions
      workspace_conditions = data_hash.select { |c| c['condition'] == 'workspace_id' }
      expect(workspace_conditions).not_to be_empty
    end
  end

  describe '#fetch_parent_module_name' do
    context 'when data_hash is blank' do
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: {}) }

      it 'returns nil' do
        expect(builder.parent_module_name).to be_nil
      end
    end

    context 'when taskable_type value is "0"' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns nil for all tasks filter' do
        expect(builder.parent_module_name).to be_nil
      end
    end

    context 'when taskable_type has a specific parent type' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['1'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns the parent module name from mapping' do
        expected_module = Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_KEY[1]
        expect(builder.parent_module_name).to eq(expected_module)
      end
    end

    context 'when data_hash is a JSON string' do
      let(:custom_conditions_json) do
        '[{"condition":"taskable_type","operator":"is_in","value":["2"]}]'
      end
      let(:params) { { data_hash: custom_conditions_json } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'parses JSON and returns correct parent module name' do
        expected_module = Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_KEY[2]
        expect(builder.parent_module_name).to eq(expected_module)
      end
    end
  end

  describe '#determine_blueprint_includes' do
    context 'when preload_models include owner and group' do
      let(:params) { { personalised_columns: [:assigned_to] } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'includes assigned_to in blueprint_includes' do
        execution_params = builder.build_execution_params

        expect(execution_params[:blueprint_includes]).to include(:assigned_to)
      end
    end

    context 'when preload_models include only owner' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] }
        ]
      end
      let(:params) { { personalised_columns: [:assigned_to], data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'includes assigned_to in blueprint_includes' do
        execution_params = builder.build_execution_params

        expect(execution_params[:blueprint_includes]).to include(:assigned_to)
      end
    end

    context 'when preload_models include taskable' do
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: {}) }

      it 'includes parent_id in blueprint_includes' do
        execution_params = builder.build_execution_params

        expect(execution_params[:blueprint_includes]).to include(:parent_id)
      end
    end

    context 'when preload_models include both owner/group and taskable' do
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: {}) }

      it 'includes both assigned_to and parent_id in blueprint_includes' do
        execution_params = builder.build_execution_params

        expect(execution_params[:blueprint_includes]).to include(:assigned_to, :parent_id)
      end
    end

    context 'when preload_models do not include owner, group, or taskable' do
      let(:params) { { personalised_columns: [:status] } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns empty blueprint_includes' do
        execution_params = builder.build_execution_params

        expect(execution_params[:blueprint_includes]).to be_empty
      end
    end

    context 'when preload_models include only flexifield_0' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] },
          { 'condition' => 'itil_task_field_data.custom_field_1', 'operator' => 'is_in', 'value' => ['value1'] }
        ]
      end
      let(:params) { { personalised_columns: [:status], data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'returns empty blueprint_includes' do
        execution_params = builder.build_execution_params

        expect(execution_params[:blueprint_includes]).to be_empty
      end
    end
  end

  describe '#build_query_params' do
    context 'with default filter' do
      let(:builder) { described_class.new(filter_name: 'my_tasks') }

      it 'builds query params with filter_name and data_hash' do
        query_params = builder.query_params

        expect(query_params[:filter_name]).to eq('my_tasks')
        expect(query_params[:data_hash]).to be_present
      end
    end

    context 'with custom data_hash' do
      let(:custom_conditions) do
        [
          { 'condition' => 'taskable_type', 'operator' => 'is_in', 'value' => ['0'] }
        ]
      end
      let(:params) { { data_hash: custom_conditions } }
      let(:builder) { described_class.new(filter_name: 'my_tasks', params: params) }

      it 'uses provided data_hash' do
        query_params = builder.query_params

        expect(query_params[:data_hash]).to eq(custom_conditions)
      end
    end

    context 'when data_hash is nil' do
      let(:builder) { described_class.new(filter_name: 'my_tasks') }

      it 'uses default filter conditions' do
        query_params = builder.query_params

        expect(query_params[:data_hash]).to be_present
        expect(query_params[:data_hash]).to eq(Task::Filters::CustomTaskFilter::TASK_DEFAULT_FILTERS['my_tasks'])
      end
    end
  end
end
