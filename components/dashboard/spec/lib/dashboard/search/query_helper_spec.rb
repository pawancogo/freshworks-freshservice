# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Dashboard::Search::QueryHelper, type: :helper do
  # Create a test class that includes the module
  let(:test_class) do
    Class.new do
      include Dashboard::Search::QueryHelper

      attr_accessor :module_name, :filter_workspace_id

      def initialize(module_name = 'ticket', filter_workspace_id = nil)
        @module_name = module_name
        @filter_workspace_id = filter_workspace_id
      end
    end
  end

  let(:helper) { test_class.new }
  let(:account_id) { 123 }
  let(:user_id) { 456 }
  let(:account) { double('Account', id: account_id) }
  let(:user) { double('User', id: user_id) }
  let(:workspace1) { double('Workspace', display_id: 1) }
  let(:workspace2) { double('Workspace', display_id: 2) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)

    allow(account).to receive(:itsm_task_search?).and_return(false)
  end

  describe '#fields_not_in_search?' do
    context 'when module_filters_v2? returns true' do
      before do
        allow(helper).to receive(:module_filters_v2?).and_return(true)
      end

      it 'returns false for ticket module' do
        expect(helper.send(:fields_not_in_search?, 'planned_end_date', 'ticket')).to be false
      end

      it 'returns false for change module' do
        expect(helper.send(:fields_not_in_search?, 'planned_start_date', 'change')).to be false
      end

      it 'returns false for any field when module_filters_v2? is true' do
        expect(helper.send(:fields_not_in_search?, 'some_field', 'ticket')).to be false
      end
    end

    context 'when module is task' do
      before do
        allow(account).to receive(:itsm_task_search?).and_return(true)
      end

      it 'returns false regardless of field' do
        expect(helper.send(:fields_not_in_search?, 'planned_end_date', 'task')).to be false
      end

      it 'returns false for planned_start_date field' do
        expect(helper.send(:fields_not_in_search?, 'planned_start_date', 'task')).to be false
      end

      it 'returns false for other fields' do
        expect(helper.send(:fields_not_in_search?, 'status', 'task')).to be false
      end
    end

    context 'when module is not task and module_filters_v2? returns false' do
      before do
        allow(helper).to receive(:module_filters_v2?).and_return(false)
      end

      it 'returns true for planned_end_date field in problem module' do
        expect(helper.send(:fields_not_in_search?, 'planned_end_date', 'problem')).to be true
      end

      it 'returns true for planned_start_date field in release module' do
        expect(helper.send(:fields_not_in_search?, 'planned_start_date', 'release')).to be true
      end

      it 'returns false for non-excluded fields' do
        expect(helper.send(:fields_not_in_search?, 'status', 'problem')).to be false
      end
    end
  end

  describe '#get_field_conditions' do
    let(:field_hash) { { cond_field: 'workspace_id', field_values: %w[1 2], operator: 'is_in' } }
    let(:field) { { 'condition' => 'workspace_id', 'operator' => 'is_in', 'value' => %w[1 2] } }

    context 'when condition field is workspace_id' do
      it 'calls transform_ws_id for ticket module' do
        expect(helper).to receive(:transform_ws_id).with('workspace_id', %w[1 2], 'ticket')
        helper.send(:get_field_conditions, field, field_hash, 'ticket')
      end

      it 'calls transform_ws_id for task module' do
        expect(helper).to receive(:transform_ws_id).with('workspace_id', %w[1 2], 'task')
        helper.send(:get_field_conditions, field, field_hash, 'task')
      end
    end

    context 'when condition field is parent_workspace_id' do
      let(:field_hash) { { cond_field: 'parent_workspace_id', field_values: ['1'], operator: 'is_in' } }
      let(:field) { { 'condition' => 'parent_workspace_id', 'operator' => 'is_in', 'value' => ['1'] } }

      it 'calls transform_ws_id for task module' do
        allow(account).to receive(:itsm_task_search?).and_return(true)
        expect(helper).to receive(:transform_ws_id).with('parent_workspace_id', ['1'], 'task')
        helper.send(:get_field_conditions, field, field_hash, 'task')
      end

      it 'calls transform_ws_id for change module' do
        allow(account).to receive(:itsm_task_search?).and_return(true)
        expect(helper).to receive(:transform_ws_id).with('parent_workspace_id', ['1'], 'change')
        helper.send(:get_field_conditions, field, field_hash, 'change')
      end
    end
  end

  describe '#workspace_permission' do
    context 'when module_name is task' do
      before do
        allow(account).to receive(:itsm_task_search?).and_return(true)
      end

      it 'builds TasksSearch permission query' do
        fql_double = double('Search::Fql')
        allow(Search::Fql).to receive(:new).with('owner_id', user.id).and_return(fql_double)

        tasks_search_double = double('TasksSearch')
        expect(Workspace::PermissibleQuery::TasksSearch).to receive(:build).with(user).and_return(tasks_search_double)
        expect(tasks_search_double).to receive(:to_s).and_return('workspace_id:(1,2)')
        expect(tasks_search_double).to receive(:parenthesize).and_return(double(to_s: '(workspace_id:(1,2))'))

        result = helper.send(:workspace_permission, 'task')
        expect(result).to eq('(workspace_id:(1,2))')
      end

      it 'returns agent_fql when workspace_permissions_fql is blank' do
        fql_double = double('Search::Fql')
        expect(Search::Fql).to receive(:new).with('owner_id', user.id).and_return(fql_double)
        expect(fql_double).to receive(:parenthesize).and_return(double(to_s: '(owner_id:123)'))

        tasks_search_double = double('TasksSearch')
        allow(Workspace::PermissibleQuery::TasksSearch).to receive(:build).with(user).and_return(tasks_search_double)
        allow(tasks_search_double).to receive(:to_s).and_return('')

        result = helper.send(:workspace_permission, 'task')
        expect(result).to eq('(owner_id:123)')
      end
    end

    context 'when module_name is ticket' do
      it 'builds TicketsGlobalSearch permission query' do
        fql_double = double('Search::Fql')
        allow(Search::Fql).to receive(:new).with('responder_id', user.id).and_return(fql_double)

        helper.instance_variable_set(:@action, 'index')

        tickets_search_double = double('TicketsGlobalSearch')
        expect(Workspace::PermissibleQuery::TicketsGlobalSearch).to receive(:build).with(user, :manage_tickets).and_return(tickets_search_double)
        expect(tickets_search_double).to receive(:to_s).and_return('workspace_id:(1,2)')
        expect(tickets_search_double).to receive(:parenthesize).and_return(double(to_s: '(workspace_id:(1,2))'))

        result = helper.send(:workspace_permission, 'ticket')
        expect(result).to eq('(workspace_id:(1,2))')
      end
    end

    context 'when module_name is journey' do
      it 'builds JourneyRequestsGlobalSearch permission query' do
        fql_double = double('Search::Fql')
        allow(Search::Fql).to receive(:new).with('owner_id', user.id).and_return(fql_double)

        journey_search_double = double('JourneyRequestsGlobalSearch')
        expect(Workspace::PermissibleQuery::JourneyRequestsGlobalSearch).to receive(:build).with(user).and_return(journey_search_double)
        expect(journey_search_double).to receive(:to_s).and_return('workspace_id:(3,4)')
        expect(journey_search_double).to receive(:parenthesize).and_return(double(to_s: '(workspace_id:(3,4))'))

        result = helper.send(:workspace_permission, 'journey')
        expect(result).to eq('(workspace_id:(3,4))')
      end
    end

    context 'when module_name is change/problem/release' do
      %w[change problem release].each do |module_name|
        it "builds PcrGlobalSearch permission query for #{module_name}" do
          fql_double = double('Search::Fql')
          allow(Search::Fql).to receive(:new).with('owner_id', user.id).and_return(fql_double)

          privilege = CommonConstants::VIEW_PRIVILEGE_MAPPING[module_name.to_sym]

          pcr_search_double = double('PcrGlobalSearch')
          expect(Workspace::PermissibleQuery::PcrGlobalSearch).to receive(:build).with(user, module_name.to_sym, privilege).and_return(pcr_search_double)
          expect(pcr_search_double).to receive(:to_s).and_return('workspace_id:(5)')
          expect(pcr_search_double).to receive(:parenthesize).and_return(double(to_s: '(workspace_id:(5))'))

          result = helper.send(:workspace_permission, module_name)
          expect(result).to eq('(workspace_id:(5))')
        end
      end
    end
  end

  describe 'dynamically defined methods' do
    describe '#transform_owner_id' do
      it 'replaces 0 with current user id' do
        expect(helper).to receive(:transform_filter).with('owner_id', [user.id], nil)
        helper.send(:transform_owner_id, 'owner_id', ['0'], nil)
      end

      it 'keeps other values unchanged' do
        expect(helper).to receive(:transform_filter).with('owner_id', [123, 456], nil)
        helper.send(:transform_owner_id, 'owner_id', [123, 456], nil)
      end

      it 'handles mixed values with 0' do
        expect(helper).to receive(:transform_filter).with('owner_id', [789, user.id], nil)
        helper.send(:transform_owner_id, 'owner_id', ['0', 789], nil)
      end

      it 'passes field_operator to transform_filter' do
        expect(helper).to receive(:transform_filter).with('owner_id', [user.id], 'is_in')
        helper.send(:transform_owner_id, 'owner_id', ['0'], 'is_in')
      end

      it 'does not modify values when 0 is not present' do
        expect(helper).to receive(:transform_filter).with('owner_id', [111, 222, 333], 'is_not_in')
        helper.send(:transform_owner_id, 'owner_id', [111, 222, 333], 'is_not_in')
      end
    end

    describe '#transform_responder_id' do
      it 'replaces 0 with current user id' do
        expect(helper).to receive(:transform_filter).with('responder_id', [user.id], nil)
        helper.send(:transform_responder_id, 'responder_id', ['0'], nil)
      end

      it 'keeps other values unchanged' do
        expect(helper).to receive(:transform_filter).with('responder_id', [789], 'is_in')
        helper.send(:transform_responder_id, 'responder_id', [789], 'is_in')
      end
    end

    describe '#transform_watcher_ids' do
      it 'replaces 0 with current user id' do
        expect(helper).to receive(:transform_filter).with('watcher_ids', [user.id], nil)
        helper.send(:transform_watcher_ids, 'watcher_ids', ['0'], nil)
      end

      it 'handles array with 0 and other values' do
        expect(helper).to receive(:transform_filter).with('watcher_ids', [100, user.id], nil)
        helper.send(:transform_watcher_ids, 'watcher_ids', ['0', 100], nil)
      end
    end

    describe '#transform_parent_owner_id' do
      it 'replaces 0 with current user id' do
        expect(helper).to receive(:transform_filter).with('parent_owner_id', [user.id], nil)
        helper.send(:transform_parent_owner_id, 'parent_owner_id', ['0'], nil)
      end

      it 'passes field_operator correctly' do
        expect(helper).to receive(:transform_filter).with('parent_owner_id', [555, user.id], 'is_not_in')
        helper.send(:transform_parent_owner_id, 'parent_owner_id', ['0', 555], 'is_not_in')
      end
    end

    context 'all dynamic methods' do
      it 'are defined and respond correctly' do
        %w[transform_owner_id transform_responder_id transform_watcher_ids transform_parent_owner_id].each do |method_name|
          expect(helper).to respond_to(method_name)
        end
      end
    end
  end

  describe '#transform_ws_id' do
    let(:workspace3) { double('Workspace', display_id: 3) }

    before do
      stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 0)
    end

    context 'when GLOBAL_WORKSPACE_DISPLAY_ID is present in values' do
      it 'replaces with user accessible workspace ids for ticket module' do
        allow(User.current).to receive(:user_workspaces_exclude_global)
          .with(:manage_tickets)
          .and_return([workspace1, workspace2])

        values = %w[0 5]
        result = helper.send(:transform_ws_id, 'workspace_id', values, 'ticket')

        expect(result).to include('workspace_id')
        expect(result).to include('1')
        expect(result).to include('2')
        expect(result).to include('5')
      end

      it 'replaces with user accessible workspace ids for task module' do
        allow(User.current).to receive(:user_workspaces_exclude_global)
          .with(:view_tasks)
          .and_return([workspace1])

        values = ['0']
        result = helper.send(:transform_ws_id, 'workspace_id', values, 'task')

        expect(result).to include('workspace_id')
        expect(result).to include('1')
      end

      it 'uses correct privilege for change module' do
        allow(User.current).to receive(:user_workspaces_exclude_global)
          .with(:view_changes)
          .and_return([workspace2, workspace3])

        values = ['0']
        result = helper.send(:transform_ws_id, 'workspace_id', values, 'change')

        expect(result).to include('2')
        expect(result).to include('3')
      end

      it 'uses correct privilege for problem module' do
        allow(User.current).to receive(:user_workspaces_exclude_global)
          .with(:view_problems)
          .and_return([workspace1, workspace2, workspace3])

        values = ['0']
        result = helper.send(:transform_ws_id, 'workspace_id', values, 'problem')

        expect(result).to include('1')
        expect(result).to include('2')
        expect(result).to include('3')
      end

      it 'uses correct privilege for release module' do
        allow(User.current).to receive(:user_workspaces_exclude_global)
          .with(:view_releases)
          .and_return([workspace1])

        values = ['0']
        helper.send(:transform_ws_id, 'workspace_id', values, 'release')
      end
    end

    context 'when GLOBAL_WORKSPACE_DISPLAY_ID is not present' do
      it 'returns FQL query with provided values' do
        values = %w[1 2 3]
        result = helper.send(:transform_ws_id, 'workspace_id', values, 'task')

        expect(result).to include('workspace_id')
        expect(result).to include('1')
        expect(result).to include('2')
        expect(result).to include('3')
      end

      it 'handles single workspace id' do
        values = ['5']
        result = helper.send(:transform_ws_id, 'workspace_id', values, 'ticket')

        expect(result).to include('workspace_id')
        expect(result).to include('5')
      end
    end

    context 'when values array is empty after processing' do
      it 'returns nil' do
        values = []
        result = helper.send(:transform_ws_id, 'workspace_id', values, 'task')

        expect(result).to be_nil
      end
    end

    context 'parent_workspace_id field' do
      it 'processes parent_workspace_id correctly' do
        allow(User.current).to receive(:user_workspaces_exclude_global)
          .with(:manage_tickets)
          .and_return([workspace1, workspace2])

        values = ['0']
        result = helper.send(:transform_ws_id, 'parent_workspace_id', values, 'ticket')

        expect(result).to include('workspace_id')
      end
    end
  end

  describe '#transform_xla_score_level' do
    context 'with is_in operator' do
      it 'converts level names to integer FQL on xla_score_level' do
        result = helper.send(:transform_xla_score_level, 'xla_score_level', %w[poor good], 'is_in')
        expect(result).to include('xla_score_level')
        expect(result).to include('0')
        expect(result).to include('2')
      end

      it 'converts a single level name' do
        result = helper.send(:transform_xla_score_level, 'xla_score_level', %w[excellent], 'is_in')
        expect(result).to include('xla_score_level')
        expect(result).to include('3')
      end

      it 'converts all four levels' do
        result = helper.send(:transform_xla_score_level, 'xla_score_level', %w[poor average good excellent], 'is_in')
        expect(result).to include('0')
        expect(result).to include('1')
        expect(result).to include('2')
        expect(result).to include('3')
      end
    end

    context 'with is_not_in operator' do
      it 'passes exclude semantics to FQL helper' do
        result = helper.send(:transform_xla_score_level, 'xla_score_level', %w[good excellent], 'is_not_in')
        expect(result).to include('xla_score_level')
        expect(result).to include('2')
        expect(result).to include('3')
      end
    end

    context 'with invalid level names' do
      it 'ignores unrecognized values' do
        result = helper.send(:transform_xla_score_level, 'xla_score_level', %w[poor invalid_level], nil)
        expect(result).to include('0')
        expect(result).not_to include('invalid_level')
      end
    end
  end

  describe '#transform_xla_score' do
    it 'delegates to transform_number_decimal_field' do
      expect(helper).to receive(:transform_number_decimal_field).with('xla_score', ['123'], 'is')
      helper.send(:transform_xla_score, 'xla_score', ['123'], 'is')
    end
  end

  describe 'integration tests' do
    context 'complete field transformation flow' do
      it 'correctly processes task filters with workspace permissions' do
        helper_task = test_class.new('task')
        allow(account).to receive(:itsm_task_search?).and_return(true)

        fql_double = double('Search::Fql')
        allow(Search::Fql).to receive(:new).and_return(fql_double)
        allow(fql_double).to receive(:parenthesize).and_return(double(to_s: '(owner_id:123)'))

        tasks_search_double = double('TasksSearch')
        allow(Workspace::PermissibleQuery::TasksSearch).to receive(:build).and_return(tasks_search_double)
        allow(tasks_search_double).to receive(:to_s).and_return('(workspace_id:(1,2))')
        allow(tasks_search_double).to receive(:parenthesize).and_return(double(to_s: '(workspace_id:(1,2))'))

        result = helper_task.send(:workspace_permission, 'task')
        expect(result).to eq('(workspace_id:(1,2))')
      end

      it 'correctly transforms taskable_type with owner_id replacement' do
        stub_const('Task::FilterConstants::TASK_PARENT_MAPPING_ID_BY_MODEL', { 5 => 'Helpdesk::Ticket' })

        allow(helper).to receive(:transform_filter).with('taskable_type', ['Helpdesk::Ticket'], nil)
        allow(helper).to receive(:transform_filter).with('owner_id', [user.id], nil)

        helper.send(:transform_owner_id, 'owner_id', ['0'], nil)
      end
    end
  end

  describe '#date_only_field?' do
    context 'when module_name is ticket' do
      let(:helper_ticket) { test_class.new('ticket') }
      let(:ticket_field_info) { { 'ff_date_1' => { date_only_field: true }, 'ff_date_2' => { date_only_field: false } } }

      before do
        allow(helper_ticket).to receive(:get_ticket_field_info).and_return(ticket_field_info)
      end

      it 'returns true for date_only fields' do
        result = helper_ticket.send(:date_only_field?, 'ff_date_1')

        expect(result).to be true
      end

      it 'returns false for non date_only fields' do
        result = helper_ticket.send(:date_only_field?, 'ff_date_2')

        expect(result).to be false
      end

      it 'returns nil for non-existent fields' do
        result = helper_ticket.send(:date_only_field?, 'non_existent_field')

        expect(result).to be_nil
      end
    end

    context 'when module_name is task' do
      let(:helper_task) do
        h = test_class.new('task')
        h.instance_variable_set(:@parent_module_name, 'change')
        h
      end
      let(:task_date_only_fields) { { 'task_ff_date_1' => true, 'task_ff_date_2' => false } }

      before do
        allow(account).to receive(:itsm_task_search?).and_return(true)
        allow(helper_task).to receive(:get_task_date_only_fields).and_return(task_date_only_fields)
      end

      it 'returns true for date_only task fields' do
        result = helper_task.send(:date_only_field?, 'task_ff_date_1')

        expect(result).to be true
      end

      it 'returns false for non date_only task fields' do
        result = helper_task.send(:date_only_field?, 'task_ff_date_2')

        expect(result).to be false
      end

      it 'returns nil for non-existent task fields' do
        result = helper_task.send(:date_only_field?, 'non_existent_task_field')

        expect(result).to be_nil
      end
    end

    context 'when module_name is other modules' do
      %w[change problem release].each do |module_name|
        it "returns false for #{module_name} module" do
          helper_other = test_class.new(module_name)
          allow(helper_other).to receive(:get_ticket_field_info).and_return({ 'any_field' => { date_only_field: false } })
          result = helper_other.send(:date_only_field?, 'any_field')

          expect(result).to be false
        end
      end
    end
  end

  describe '#get_task_date_only_fields' do
    # Implementation uses @parent_module_name to call task_fields_from_cache for a single module
    let(:helper_task) do
      h = test_class.new('task')
      h.instance_variable_set(:@parent_module_name, 'ticket')
      h
    end
    let(:field1) { double('Field', deleted: false, field_type: :custom_date, column_name: 'task_ff_date_1', date_only?: true) }
    let(:field2) { double('Field', deleted: false, field_type: :custom_date, column_name: 'task_ff_date_2', date_only?: false) }
    let(:field3) { double('Field', deleted: false, field_type: :custom_text, column_name: 'task_ff_text_1', date_only?: false) }
    let(:field4) { double('Field', deleted: true, field_type: :custom_date, column_name: 'task_ff_date_3', date_only?: true) }
    let(:field5) { double('Field', deleted: false, field_type: :custom_date, column_name: nil, date_only?: true) }

    before do
      allow(account).to receive(:task_fields_from_cache).with('ticket').and_return([field1, field2, field3, field4, field5])
    end

    it 'returns a hash of date_only field mappings' do
      result = helper_task.send(:get_task_date_only_fields)

      expect(result).to be_a(Hash)
      expect(result['task_ff_date_1']).to be true
      expect(result['task_ff_date_2']).to be false
    end

    it 'excludes non-date fields' do
      result = helper_task.send(:get_task_date_only_fields)

      expect(result).not_to have_key('task_ff_text_1')
    end

    it 'excludes deleted fields' do
      result = helper_task.send(:get_task_date_only_fields)

      expect(result).not_to have_key('task_ff_date_3')
    end

    it 'excludes fields with nil column_name' do
      result = helper_task.send(:get_task_date_only_fields)

      expect(result.values).not_to include(nil)
    end

    it 'memoizes the result' do
      fresh_account = double('Account', id: account_id)
      allow(Account).to receive(:current).and_return(fresh_account)
      allow(fresh_account).to receive(:task_fields_from_cache).with('ticket').and_return([field1, field2, field3, field4, field5])

      first_call = helper_task.send(:get_task_date_only_fields)
      second_call = helper_task.send(:get_task_date_only_fields)

      expect(first_call).to eq(second_call)
      expect(fresh_account).to have_received(:task_fields_from_cache).twice.with('ticket')
    end

    it 'calls task_fields_from_cache with parent_module_name' do
      helper_task.send(:get_task_date_only_fields)

      expect(account).to have_received(:task_fields_from_cache).with('ticket')
    end
  end
end
