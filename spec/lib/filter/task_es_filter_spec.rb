# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Filter::TaskEsFilter, type: :helper do
  let(:account) { @account }
  let(:user) { @agent }
  let(:workspace_id) { Workspace.current.display_id }
  let(:parent_module_name) { :ticket }
  let(:request_id) { 'test-request-id-123' }

  let(:base_filter_params) do
    {
      filter_name: 'all_tasks',
      data_hash: nil,
      conditions: [],
      page: 1,
      per_page: 30,
      query_hash: {},
      wf_order: 'created_at',
      wf_order_type: 'desc',
      search_preload_models: [],
      workspace_id: workspace_id
    }
  end

  before do
    allow(User).to receive(:current).and_return(user)
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#initialize' do
    it 'initializes with valid filter params and permitted args only' do
      params = base_filter_params.merge(unauthorized_param: 'should_be_ignored')
      filter = described_class.new(params, parent_module_name, request_id)

      expect(filter.args[:filter_name]).to eq('all_tasks')
      expect(filter.args[:page]).to eq(1)
      expect(filter.args[:per_page]).to eq(30)
      expect(filter.args[:unauthorized_param]).to be_nil
      expect(filter.next).to be true
      expect(filter.parent_module_name).to eq(parent_module_name)
    end

    it 'sets offset to 0 on initialize (offset is calculated later by calc_tasks_offset)' do
      params = base_filter_params.merge(page: 3, per_page: 25)
      filter = described_class.new(params, parent_module_name)

      expect(filter.offset).to eq(0)
    end

    it 'sets offset to 0 for first page' do
      params = base_filter_params.merge(page: 1, per_page: 30)
      filter = described_class.new(params, parent_module_name)

      expect(filter.offset).to eq(0)
    end

    it 'handles default page and per_page values' do
      minimal_params = { filter_name: 'test' }
      filter = described_class.new(minimal_params, parent_module_name)

      expect(filter.offset).to eq(0) # (1-1) * 30
    end

    it 'stores request_id when provided' do
      filter = described_class.new(base_filter_params, parent_module_name, request_id)

      expect(filter.instance_variable_get(:@request_id)).to eq(request_id)
    end

    it 'allows nil request_id' do
      filter = described_class.new(base_filter_params, parent_module_name, nil)

      expect(filter.instance_variable_get(:@request_id)).to be_nil
    end
  end

  describe '#filter' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name, request_id) }
    let(:conditions) { [{ 'condition' => 'status', 'operator' => 'is', 'value' => [1, 2] }] }
    let(:transformed_query) { "status:(1,2)" }
    # build_itil_fql_query appends archived-ticket exclusion to the transformed query
    let(:itil_fql_query) { "#{transformed_query} AND -taskable_type:'Helpdesk::ArchivedDB::Ticket'" }
    let(:task_results) { %w[task1 task2 task3] }

    before do
      allow(filter).to receive(:fetch_filter_conditions).and_return(conditions)
      allow(filter).to receive(:transform_fields).with(conditions, 'ticket_tasks', true).and_return(transformed_query)
      allow(filter).to receive(:get_task_ids).with(itil_fql_query).and_return(task_results)
    end

    it 'fetches filter conditions, transforms fields, and returns task ids' do
      result = filter.filter

      expect(filter).to have_received(:fetch_filter_conditions)
      expect(filter).to have_received(:transform_fields).with(conditions, 'ticket_tasks', true)
      expect(filter).to have_received(:get_task_ids).with(itil_fql_query)
      expect(result).to eq(task_results)
    end

    it 'updates args with fetched conditions' do
      filter.filter

      expect(filter.args[:conditions]).to eq(conditions)
    end
  end

  describe '#fql_query' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name, request_id) }
    let(:conditions) { [{ 'condition' => 'status', 'operator' => 'is', 'value' => [1, 2] }] }
    let(:transformed_query) { "status:(1,2)" }
    # build_itil_fql_query appends archived-ticket exclusion
    let(:itil_fql_query) { "#{transformed_query} AND -taskable_type:'Helpdesk::ArchivedDB::Ticket'" }

    before do
      allow(filter).to receive(:fetch_filter_conditions).and_return(conditions)
      allow(filter).to receive(:transform_fields).with(conditions, 'ticket_tasks', true).and_return(transformed_query)
    end

    it 'fetches conditions and transforms them to FQL query' do
      result = filter.fql_query

      expect(filter).to have_received(:fetch_filter_conditions)
      expect(filter).to have_received(:transform_fields).with(conditions, 'ticket_tasks', true)
      expect(result).to eq(itil_fql_query)
    end

    it 'updates args[:conditions] with fetched conditions' do
      filter.fql_query

      expect(filter.args[:conditions]).to eq(conditions)
    end
  end

  describe '#fetch_filter_conditions' do
    context 'when data_hash is nil' do
      it 'returns default conditions' do
        filter = described_class.new(base_filter_params, parent_module_name)
        conditions = filter.send(:fetch_filter_conditions)

        expect(conditions).to eq(described_class::DEFAULT_CONDITIONS)
        expect(conditions.first['condition']).to eq('deleted')
        expect(conditions.first['value']).to be false
      end
    end

    context 'when data_hash is a hash object' do
      it 'uses hash directly' do
        data_hash = [{ 'condition' => 'group_id', 'operator' => 'is', 'value' => [5] }]
        params = base_filter_params.merge(data_hash: data_hash)
        filter = described_class.new(params, parent_module_name)

        conditions = filter.send(:fetch_filter_conditions)

        expect(conditions).to eq(described_class::DEFAULT_CONDITIONS + data_hash)
      end
    end

    context 'when data_hash is a JSON string' do
      it 'parses JSON string and returns conditions' do
        json_string = '[{"condition":"status","operator":"is","value":[1,2]}]'
        params = base_filter_params.merge(data_hash: json_string)
        filter = described_class.new(params, parent_module_name)

        conditions = filter.send(:fetch_filter_conditions)

        expected_conditions = described_class::DEFAULT_CONDITIONS + [{ 'condition' => 'status', 'operator' => 'is', 'value' => [1, 2] }]
        expect(conditions).to eq(expected_conditions)
      end
    end
  end

  describe '#search_args' do
    it 'returns correct search arguments with defaults' do
      filter = described_class.new(base_filter_params, parent_module_name)
      args = filter.send(:search_args)

      expect(args).to include(
        size: 30,
        page: 1,
        sort_direction: 'desc',
        account_id: account.id
      )
    end

    it 'uses provided sort order and direction' do
      params = base_filter_params.merge(wf_order: 'status', wf_order_type: 'asc')
      filter = described_class.new(params, parent_module_name)
      args = filter.send(:search_args)

      expect(args[:sort_by]).to eq('status')
      expect(args[:sort_direction]).to eq('asc')
    end

    it 'handles custom page and per_page values' do
      params = base_filter_params.merge(page: 5, per_page: 50)
      filter = described_class.new(params, parent_module_name)
      args = filter.send(:search_args)

      expect(args[:page]).to eq(5)
      expect(args[:size]).to eq(50)
    end

    context 'when page is 334 and per_page is 30 (ES 10k limit workaround)' do
      it 'adjusts to page 1000 with per_page 10' do
        params = base_filter_params.merge(page: 334, per_page: 30)
        filter = described_class.new(params, parent_module_name)
        args = filter.send(:search_args)

        expect(args[:page]).to eq(1000)
        expect(args[:size]).to eq(10)
      end
    end
  end

  describe '#my_tasks_view?' do
    it 'returns true when filter_name is my_tasks' do
      params = base_filter_params.merge(filter_name: 'my_tasks')
      filter = described_class.new(params, parent_module_name)

      expect(filter.send(:my_tasks_view?)).to be true
    end

    it 'returns false for other filter names' do
      params = base_filter_params.merge(filter_name: 'all_tasks')
      filter = described_class.new(params, parent_module_name)

      expect(filter.send(:my_tasks_view?)).to be false
    end

    it 'returns false when filter_name is nil' do
      params = base_filter_params.merge(filter_name: nil)
      filter = described_class.new(params, parent_module_name)

      expect(filter.send(:my_tasks_view?)).to be false
    end
  end

  describe '#calc_tasks_offset' do
    it 'calculates offset for page 1' do
      params = base_filter_params.merge(page: 1, per_page: 30)
      filter = described_class.new(params, parent_module_name)
      filter.send(:calc_tasks_offset)

      expect(filter.offset).to eq(0)
    end

    it 'calculates offset for page 2' do
      params = base_filter_params.merge(page: 2, per_page: 30)
      filter = described_class.new(params, parent_module_name)
      filter.send(:calc_tasks_offset)

      expect(filter.offset).to eq(30)
    end

    it 'calculates offset for page 10 with per_page 25' do
      params = base_filter_params.merge(page: 10, per_page: 25)
      filter = described_class.new(params, parent_module_name)
      filter.send(:calc_tasks_offset)

      expect(filter.offset).to eq(225) # (10-1) * 25
    end

    it 'handles default values when page and per_page are not provided' do
      minimal_params = { filter_name: 'test' }
      filter = described_class.new(minimal_params, parent_module_name)
      filter.send(:calc_tasks_offset)

      expect(filter.offset).to eq(0) # (1-1) * 30
    end
  end

  describe '#reset_pagy_data' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name) }

    it 'sets next to false' do
      filter.instance_variable_set(:@next, true)
      filter.send(:reset_pagy_data, 5)

      expect(filter.next).to be false
    end

    it 'resets offset to 0 when filtered_tasks_size is 0' do
      filter.send(:reset_pagy_data, 0)

      expect(filter.offset).to eq(0)
    end

    it 'preserves offset when filtered_tasks_size is greater than 0' do
      filter.instance_variable_set(:@offset, 30)
      filter.send(:reset_pagy_data, 5)

      expect(filter.offset).to eq(30)
    end
  end

  describe '#partition_task_ids' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name) }

    it 'partitions numeric and non-numeric task ids' do
      task_ids = %w[123 456 FR-789 FR-101 999]
      itil_ids, fr_ids = filter.send(:partition_task_ids, task_ids)

      expect(itil_ids).to eq(%w[123 456 999])
      expect(fr_ids).to eq(%w[FR-789 FR-101])
    end

    it 'returns all ids as numeric when all are numeric' do
      task_ids = %w[123 456 789]
      itil_ids, fr_ids = filter.send(:partition_task_ids, task_ids)

      expect(itil_ids).to eq(%w[123 456 789])
      expect(fr_ids).to be_empty
    end

    it 'returns all ids as non-numeric when none are numeric' do
      task_ids = %w[FR-123 FR-456]
      itil_ids, fr_ids = filter.send(:partition_task_ids, task_ids)

      expect(itil_ids).to be_empty
      expect(fr_ids).to eq(%w[FR-123 FR-456])
    end

    it 'handles empty array' do
      itil_ids, fr_ids = filter.send(:partition_task_ids, [])

      expect(itil_ids).to be_empty
      expect(fr_ids).to be_empty
    end
  end

  describe '#numeric_task_id?' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name) }

    it 'returns true for numeric string' do
      expect(filter.send(:numeric_task_id?, '12345')).to be true
    end

    it 'returns true for integer' do
      expect(filter.send(:numeric_task_id?, 12345)).to be true
    end

    it 'returns false for alphanumeric string' do
      expect(filter.send(:numeric_task_id?, 'FR-123')).to be false
    end

    it 'returns false for string with letters' do
      expect(filter.send(:numeric_task_id?, '123abc')).to be false
    end

    it 'returns false for empty string' do
      expect(filter.send(:numeric_task_id?, '')).to be false
    end

    it 'returns false for string with special characters' do
      expect(filter.send(:numeric_task_id?, '123-456')).to be false
    end
  end

  describe '#transform_parent_group_id' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name) }
    let(:privileged_groups) { [10, 20, 30] }

    before do
      allow(user).to receive(:privileged_groups).with(:manage_tickets).and_return(privileged_groups)
      allow(filter).to receive(:transform_filter).and_return("parent_group_id:(5,10,20,30)")
    end

    context 'when values include special value 0' do
      it 'replaces 0 with user privileged group ids' do
        values = %w[0 5]
        filter.send(:transform_parent_group_id, 'parent_group_id', values, 'is_in')

        expect(user).to have_received(:privileged_groups).with(:manage_tickets)
        expect(values).to eq(['5', 10, 20, 30])
        expect(filter).to have_received(:transform_filter).with('parent_group_id', ['5', 10, 20, 30], 'is_in')
      end

      it 'handles values with only 0' do
        values = ['0']
        filter.send(:transform_parent_group_id, 'parent_group_id', values, nil)

        expect(values).to eq(privileged_groups)
      end
    end

    context 'when values do not include 0' do
      it 'transforms filter without modification' do
        values = %w[5 10]
        filter.send(:transform_parent_group_id, 'parent_group_id', values, 'is_in')

        expect(user).not_to have_received(:privileged_groups)
        expect(filter).to have_received(:transform_filter).with('parent_group_id', %w[5 10], 'is_in')
      end
    end

    context 'when parent_module_name is different' do
      let(:parent_module_name) { :change }

      it 'uses correct privilege mapping' do
        allow(user).to receive(:privileged_groups).with(:view_changes).and_return(privileged_groups)
        values = ['0']

        filter.send(:transform_parent_group_id, 'parent_group_id', values, nil)

        expect(user).to have_received(:privileged_groups).with(:view_changes)
      end
    end
  end

  describe '#transform_group_id' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name) }
    let(:agent_group_ids) { [10, 20, 30] }
    let(:agent_groups_relation) { double('agent_groups', pluck: agent_group_ids) }

    before do
      allow(user).to receive(:agent_groups).and_return(agent_groups_relation)
      allow(agent_groups_relation).to receive(:pluck).with(:group_id).and_return(agent_group_ids)
      allow(filter).to receive(:transform_filter).and_return("group_id:(5,10,20,30)")
    end

    context 'when values include special value 0' do
      it 'deletes 0 and concats User.current.agent_groups.pluck(:group_id) into values' do
        values = %w[0 5]
        filter.send(:transform_group_id, 'group_id', values, 'is_in')

        expect(User.current).to eq(user)
        expect(user).to have_received(:agent_groups)
        expect(agent_groups_relation).to have_received(:pluck).with(:group_id)
        expect(values).to eq(['5', 10, 20, 30])
        expect(filter).to have_received(:transform_filter).with('group_id', ['5', 10, 20, 30], 'is_in')
      end

      it 'handles values with only 0' do
        values = ['0']
        filter.send(:transform_group_id, 'group_id', values, nil)

        expect(user).to have_received(:agent_groups)
        expect(agent_groups_relation).to have_received(:pluck).with(:group_id)
        expect(values).to eq(agent_group_ids)
      end
    end

    context 'when values do not include 0' do
      it 'transforms filter without modification' do
        values = %w[5 10]
        filter.send(:transform_group_id, 'group_id', values, 'is_in')

        expect(user).not_to have_received(:agent_groups)
        expect(filter).to have_received(:transform_filter).with('group_id', %w[5 10], 'is_in')
      end
    end
  end

  describe '#transform_status' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name) }
    let(:unresolved_status_ids) { [1, 2, 3, 5] }

    before do
      allow(Task::Status).to receive(:fetch_unresolved_status_ids).and_return(unresolved_status_ids)
      allow(filter).to receive(:transform_filter).and_return("status:(1,2,3,5)")
    end

    context 'when values include special value 0' do
      it 'replaces 0 with unresolved status ids for parent module' do
        values = ['0']
        filter.send(:transform_status, 'status', values, 'is_in')

        expect(values).to include(1, 2, 3, 5)
        expect(filter).to have_received(:transform_filter)
      end

      it 'combines 0 replacement with other provided values' do
        values = %w[0 10]
        filter.send(:transform_status, 'status', values, nil)

        expect(values).to include('10', 1, 2, 3, 5)
      end
    end

    context 'when values do not include 0' do
      it 'transforms filter without modification' do
        values = %w[1 2]
        filter.send(:transform_status, 'status', values, 'is_in')

        expect(filter).to have_received(:transform_filter).with('status', %w[1 2], 'is_in')
      end
    end

    context 'when parent_module_name is nil' do
      let(:filter) { described_class.new(base_filter_params, nil) }

      before do
        stub_const('Filter::TaskEsFilter::TASK_PARENT_MAPPING_ID_BY_KEY', Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_KEY)
        allow(Task::Status).to receive(:fetch_unresolved_status_ids).and_return(unresolved_status_ids)
        allow(filter).to receive(:transform_filter).and_return("status:(1,2,3,5)")
      end

      it 'fetches unresolved statuses for all parent modules' do
        values = ['0']
        filter.send(:transform_status, 'status', values, 'is_in')

        expect(filter).to have_received(:transform_filter)
      end
    end
  end

  describe '#transform_ws_id' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name) }
    let(:visible_workspace_display_ids) { [101, 102] }
    let(:visible_workspaces) do
      visible_workspace_display_ids.map { |id| double('Workspace', display_id: id) }
    end
    let(:workspaces_from_cache_chain) do
      chain = double('workspaces_from_cache')
      allow(chain).to receive(:visible).and_return(visible_workspaces)
      chain
    end

    before do
      allow(account).to receive(:workspaces_from_cache).and_return(workspaces_from_cache_chain)
    end

    it 'replaces global workspace token with all visible account workspace display ids' do
      values = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s, '200']
      result = filter.send(:transform_ws_id, 'workspace_id', values, 'task')

      expect(values).to include('200', 101, 102)
      expect(values).not_to include(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)
      expect(result).to include('workspace_id')
    end

    it 'builds freshquery with provided values when global token is not included' do
      values = %w[101 102]
      result = filter.send(:transform_ws_id, 'workspace_id', values, 'task')

      expect(account).not_to have_received(:workspaces_from_cache)
      expect(result).to include('workspace_id')
    end

    it 'returns nil when visible workspaces are empty after expanding global' do
      allow(workspaces_from_cache_chain).to receive(:visible).and_return([])

      values = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
      result = filter.send(:transform_ws_id, 'workspace_id', values, 'task')

      expect(result).to be_nil
    end

    context 'multi-workspace accounts with partial user workspace access (empty Workspace / Parent Workspace filter)' do

      let(:visible_workspace_display_ids) { [201, 202] }

      it 'expands global using all visible account workspaces from workspaces_from_cache.visible' do
        values = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
        result = filter.send(:transform_ws_id, 'workspace_id', values.dup, 'task')

        expect(workspaces_from_cache_chain).to have_received(:visible)
        expect(result).to include('workspace_id:201')
        expect(result).to include('workspace_id:202')
      end

      it 'does not use user privileged workspaces for expansion' do
        expect(user).not_to receive(:user_workspaces_for_privileges)

        values = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
        filter.send(:transform_ws_id, 'workspace_id', values.dup, 'task')
      end

      it 'includes every visible workspace id, not only those the user would have task-view privilege on TC-61816619' do

        allow(user).to receive(:user_workspaces_for_privileges).with(Task::FilterConstants::TASK_VIEW_PRIVILEGES).and_return(
          [double('UserWorkspace', display_id: 201)]
        )

        values = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
        result = filter.send(:transform_ws_id, 'workspace_id', values.dup, 'task')

        expect(result).to include('workspace_id:202')
      end

      it 'applies the same expansion for parent_workspace_id as for workspace_id' do
        values = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s]
        result = filter.send(:transform_ws_id, 'parent_workspace_id', values.dup, 'task')

        expect(result).to include('parent_workspace_id:201')
        expect(result).to include('parent_workspace_id:202')
      end
    end
  end

  describe '#transform_taskable_type' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name) }
    let(:itil_fql) { "taskable_type:('Helpdesk::Ticket','Itil::Change','Itil::Problem','Itil::Release')" }

    before do
      allow(filter).to receive(:to_fql_csv_notation).and_return(itil_fql)
      allow(filter).to receive(:transform_filter).and_return("taskable_type:'Helpdesk::Ticket'")
    end

    context 'when value is 0 (all types)' do
      it 'returns FQL for all ITIL taskable types via to_fql_csv_notation' do
        values = ['0']
        result = filter.send(:transform_taskable_type, 'taskable_type', values, 'is_in')

        expect(result).to eq(itil_fql)
        expect(filter).to have_received(:to_fql_csv_notation).with(key: 'taskable_type', values: kind_of(Array), enclose_string: true)
      end
    end

    context 'when value is 101 (Freshrelease)' do
      it 'maps to Freshrelease::Projects and calls transform_filter' do
        values = ['101']
        result = filter.send(:transform_taskable_type, 'taskable_type', values, nil)

        expect(filter).to have_received(:transform_filter).with('taskable_type', ['Freshrelease::Projects'], nil)
        expect(result).to eq("taskable_type:'Helpdesk::Ticket'")
      end
    end

    context 'when value is a specific ITIL type' do
      it 'maps to correct model name and transforms filter' do
        values = ['5']
        filter.send(:transform_taskable_type, 'taskable_type', values, 'is_in')

        expect(filter).to have_received(:transform_filter).with('taskable_type', ['Helpdesk::Ticket'], 'is_in')
      end
    end
  end

  describe '#transform_due_date' do
    let(:filter) { described_class.new(base_filter_params, parent_module_name) }

    before do
      allow(Itil::ItTask).to receive(:permissible_taskable_types).and_return(['Helpdesk::Ticket', 'Itil::Change'])
      allow(Task::Status).to receive(:fetch_active_and_ola_enabled_status_ids).and_return([1, 2, 3])

      time_zone = double('TimeZone')
      now = double('Time')
      allow(Time).to receive(:zone).and_return(time_zone)
      allow(time_zone).to receive(:now).and_return(now)
      allow(now).to receive(:utc).and_return(double(iso8601: '2025-12-01T10:00:00Z'))
      allow(now).to receive(:beginning_of_day).and_return(double(utc: double(iso8601: '2025-12-01T00:00:00Z')))
      allow(now).to receive(:end_of_day).and_return(double(utc: double(iso8601: '2025-12-01T23:59:59Z')))

      tomorrow = double('Time')
      allow(now).to receive(:tomorrow).and_return(tomorrow)
      allow(tomorrow).to receive(:beginning_of_day).and_return(double(utc: double(iso8601: '2025-12-02T00:00:00Z')))
      allow(tomorrow).to receive(:end_of_day).and_return(double(utc: double(iso8601: '2025-12-02T23:59:59Z')))

      allow(filter).to receive(:to_fql_csv_notation).and_return("status:(1,2,3)")
      allow(filter).to receive(:add_or_condition) { |arr| "(#{arr.join(' OR ')})" }
      # Stub 8.hours.from_now for the due_next_eight case
      hours_from_now = double(utc: double(iso8601: '2025-12-01T18:00:00Z'))
      allow_any_instance_of(ActiveSupport::Duration).to receive(:from_now).and_return(hours_from_now)
    end

    it 'transforms overdue filter with OLA statuses' do
      result = filter.send(:transform_due_date, 'due_date', [Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due].to_s])

      expect(result).to include("due_date:<")
      expect(result).to include("taskable_type:'Helpdesk::Ticket'")
      expect(result).to include("taskable_type:'Itil::Change'")
      expect(result).to include("status:(1,2,3)")
    end

    it 'transforms due today filter' do
      result = filter.send(:transform_due_date, 'due_date', [Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_today].to_s])

      expect(result).to include("due_date:>")
      expect(result).to include("due_date:<")
    end

    it 'transforms due tomorrow filter' do
      result = filter.send(:transform_due_date, 'due_date', [Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_tomo].to_s])

      expect(result).to include("due_date:>'2025-12-02T00:00:00Z'")
      expect(result).to include("due_date:<'2025-12-02T23:59:59Z'")
    end

    it 'transforms due next 8 hours filter' do
      result = filter.send(:transform_due_date, 'due_date', [Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_next_eight].to_s])

      expect(result).to include("due_date:>'2025-12-01T10:00:00Z'")
      expect(result).to include("due_date:<'2025-12-01T18:00:00Z'")
    end

    it 'transforms upcoming filter' do
      result = filter.send(:transform_due_date, 'due_date', [Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:upcoming].to_s])

      expect(result).to include("due_date:>'2025-12-01T10:00:00Z'")
    end

    it 'combines multiple filters with OR' do
      result = filter.send(:transform_due_date, 'due_date', [
        Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:all_due].to_s,
        Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:due_today].to_s,
        Task::ApiTasksContants::DUE_BY_TYPES_KEYS_BY_TOKEN[:upcoming].to_s
      ])

      expect(result).to include(' OR ')
      expect(result).to include("taskable_type:'Helpdesk::Ticket'")
    end

    context 'when value is a custom date range' do
      it 'transforms date range filter' do
        time_zone = double('TimeZone')
        allow(Time).to receive(:zone).and_return(time_zone)

        start_date_obj = double(utc: double(iso8601: '2025-12-01T00:00:00Z'))
        end_date_obj = double(end_of_day: double(utc: double(iso8601: '2025-12-31T23:59:59Z')))
        date_range_value = '20251201-20251231'
        allow(time_zone).to receive(:parse).with('20251201').and_return(start_date_obj)
        allow(time_zone).to receive(:parse).with('20251231').and_return(end_date_obj)

        result = filter.send(:transform_due_date, 'due_date', [date_range_value])

        expect(result).to include("due_date:>'2025-12-01T00:00:00Z'")
        expect(result).to include("due_date:<'2025-12-31T23:59:59Z'")
      end
    end
  end

  describe 'constants' do
    it 'defines PERMITTED_ARGS with correct keys' do
      expect(described_class::PERMITTED_ARGS).to contain_exactly(
        :filter_name, :data_hash, :conditions, :page, :per_page, :query_hash,
        :wf_order, :wf_order_type, :search_preload_models, :blueprint_includes
      )
    end

    it 'defines DEFAULT_CONDITIONS correctly' do
      expect(described_class::DEFAULT_CONDITIONS).to eq([
        { 'condition' => 'deleted', 'operator' => 'is', 'value' => false }
      ])
    end

    it 'freezes DEFAULT_CONDITIONS to prevent modification' do
      expect(described_class::DEFAULT_CONDITIONS).to be_frozen
    end

    it 'defines ES_CONTEXT with correct structure' do
      expect(described_class::ES_CONTEXT).to eq({
        documents: 'taskanalytics',
        search_type: 'Itil::ItTask',
        context: :searchTaskApi
      })
    end

    it 'freezes ES_CONTEXT to prevent modification' do
      expect(described_class::ES_CONTEXT).to be_frozen
    end
  end
end
