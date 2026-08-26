# frozen_string_literal: true

# Add ActiveSupport-style methods for unit tests
Array.class_eval { def present?; !empty?; end } unless Array.method_defined?(:present?)
NilClass.class_eval { def present?; false; end } unless NilClass.method_defined?(:present?)
String.class_eval { def camelize; split('_').map(&:capitalize).join; end } unless String.method_defined?(:camelize)

# Create namespace and parent class before requiring implementation
Object.const_set('Workspace', Class.new) unless Object.const_defined?('Workspace')
Workspace.const_set('PermissibleQuery', Module.new) unless Workspace.const_defined?('PermissibleQuery')

unless Workspace::PermissibleQuery.const_defined?('Base')
  base_class = Class.new do
    attr_reader :module_name, :privilege

    def initialize(user, module_name, privilege)
      @user = user
      @module_name = module_name
      @privilege = privilege
    end
  end
  Workspace::PermissibleQuery.const_set('Base', base_class)
end

require "#{ROOT}/lib/workspace/permissible_query/tasks_search"

RSpec.describe 'Workspace::PermissibleQuery::TasksSearch', type: :unit do

  let(:klass) { Workspace::PermissibleQuery::TasksSearch }
  let(:user) { double('User', id: 123) }
  let(:account) { double('Account') }
  let(:workspace1) { double('Workspace', display_id: 1) }
  let(:workspace2) { double('Workspace', display_id: 2) }
  let(:workspace3) { double('Workspace', display_id: 3) }
  let(:group1) { double('Group', id: 10) }
  let(:group2) { double('Group', id: 20) }
  let(:group3) { double('Group', id: 30) }

  let(:search_fql_class) { class_double('Search::Fql') }
  let(:fql_instance) { instance_double('Search::Fql', query: 'test_query') }
  let(:generic_query_class) { class_double('Search::Fql::GenericQuery') }
  let(:generic_query_instance) { instance_double('Search::Fql::GenericQuery') }
  let(:group_query_class) { class_double('Search::Fql::GroupQuery') }
  let(:group_query_instance) { instance_double('Search::Fql::GroupQuery') }

  before do
    stub_const('Account', Class.new) unless defined?(Account)
    stub_const('Search::Fql', search_fql_class)
    stub_const('Search::Fql::GenericQuery', generic_query_class)
    stub_const('Search::Fql::GroupQuery', group_query_class)
    stub_const('CommonConstants::ITIL_MODULES', [:problem, :change, :release])

    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:workspaces_from_cache).and_return([workspace1, workspace2, workspace3])
    allow(account).to receive(:groups_from_cache).and_return([group1, group2, group3])
    allow(account).to receive(:features_included?).with(:itil_modules).and_return(true)
    allow(account).to receive(:secret_groups_enabled?).and_return(false)

    allow(search_fql_class).to receive(:new).and_return(fql_instance)
    allow(search_fql_class).to receive(:create_from_query).and_return(fql_instance)
    allow(fql_instance).to receive(:f_or).and_return(fql_instance)
    allow(fql_instance).to receive(:f_and).and_return(fql_instance)
    allow(fql_instance).to receive(:parenthesize).and_return(fql_instance)

    allow(generic_query_class).to receive(:new).and_return(generic_query_instance)
    allow(generic_query_instance).to receive(:build_condition).and_return('workspace_condition')

    allow(group_query_class).to receive(:new).and_return(group_query_instance)
    allow(group_query_instance).to receive(:build_condition).and_return('group_condition')
  end

  describe 'SCOPES_MAPPING_BY_TASKABLE_TYPE' do
    it 'maps taskable types to scope keys' do
      expect(klass::SCOPES_MAPPING_BY_TASKABLE_TYPE).to eq({
        "Helpdesk::Ticket": :ticket_scopes,
        "Itil::Problem": :problem_scopes,
        "Itil::Change": :change_scopes,
        "Itil::Release": :release_scopes
      })
    end
  end

  describe '.build' do
    it 'creates instance and calls build' do
      instance = instance_double(klass)
      expect(klass).to receive(:new).with(user).and_return(instance)
      expect(instance).to receive(:build).and_return(fql_instance)

      expect(klass.build(user)).to eq(fql_instance)
    end
  end

  describe '#initialize' do
    it 'sets instance variables correctly' do
      instance = klass.new(user)
      expect(instance.instance_variable_get(:@user)).to eq(user)
      expect(instance.instance_variable_get(:@module_name)).to eq(:task)
      expect(instance.instance_variable_get(:@privilege)).to eq('')
    end
  end

  describe '#build' do
    subject(:instance) { klass.new(user) }

    let(:ticket_scopes) { { all: { ws: [1, 2], gp: [] } } }
    let(:problem_scopes) { {} }
    let(:change_scopes) { {} }
    let(:release_scopes) { {} }

    before do
      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with(:ticket, :manage_tickets).and_return(ticket_scopes)
      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with(:problem, :view_problems).and_return(problem_scopes)
      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with(:change, :view_changes).and_return(change_scopes)
      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with(:release, :view_releases).and_return(release_scopes)
      allow(user).to receive(:user_workspaces).with(:manage_tickets).and_return([workspace1])
      allow(user).to receive(:user_workspaces).with(:view_problems).and_return([])
      allow(user).to receive(:user_workspaces).with(:view_changes).and_return([])
      allow(user).to receive(:user_workspaces).with(:view_releases).and_return([])
      allow(user).to receive(:agent_group_ids).and_return([])
    end

    it 'returns Search::Fql object' do
      expect(instance.build).to eq(fql_instance)
    end

    it 'calls initialize_query' do
      expect(instance).to receive(:initialize_query).and_call_original
      instance.build
    end
  end

  describe '#permissible_modules' do
    subject(:instance) { klass.new(user) }

    context 'when user has ticket access' do
      before do
        allow(user).to receive(:user_workspaces).with(:manage_tickets).and_return([workspace1])
        allow(user).to receive(:user_workspaces).with(:view_problems).and_return([])
        allow(user).to receive(:user_workspaces).with(:view_changes).and_return([])
        allow(user).to receive(:user_workspaces).with(:view_releases).and_return([])
      end

      it 'includes Helpdesk::Ticket' do
        expect(instance.send(:permissible_modules)).to include(:"Helpdesk::Ticket")
      end
    end

    context 'when user has no ticket access' do
      before do
        allow(user).to receive(:user_workspaces).and_return([])
      end

      it 'does not include Helpdesk::Ticket' do
        expect(instance.send(:permissible_modules)).not_to include("Helpdesk::Ticket")
      end
    end

    context 'with ITIL modules access' do
      before do
        allow(user).to receive(:user_workspaces).with(:manage_tickets).and_return([])
        allow(user).to receive(:user_workspaces).with(:view_problems).and_return([workspace1])
        allow(user).to receive(:user_workspaces).with(:view_changes).and_return([workspace2])
        allow(user).to receive(:user_workspaces).with(:view_releases).and_return([])
      end

      it 'includes accessible ITIL modules' do
        result = instance.send(:permissible_modules)
        expect(result).to include(:"Itil::Problem", :"Itil::Change")
        expect(result).not_to include(:"Itil::Release")
      end
    end

    context 'when ITIL modules feature disabled' do
      before do
        allow(account).to receive(:features_included?).with(:itil_modules).and_return(false)
        allow(user).to receive(:user_workspaces).with(:manage_tickets).and_return([workspace1])
      end

      it 'only checks ticket access' do
        expect(instance.send(:permissible_modules)).to eq([:"Helpdesk::Ticket"])
      end
    end
  end

  describe '#partial_access_to_modules?' do
    subject(:instance) { klass.new(user) }

    it 'returns true when user has workspaces' do
      allow(user).to receive(:user_workspaces).with(:manage_tickets).and_return([workspace1])
      expect(instance.send(:partial_access_to_modules?, :manage_tickets)).to be true
    end

    it 'returns false when user has no workspaces' do
      allow(user).to receive(:user_workspaces).with(:manage_tickets).and_return([])
      expect(instance.send(:partial_access_to_modules?, :manage_tickets)).to be false
    end
  end

  describe '#fetch_workspace_scopes' do
    subject(:instance) { klass.new(user) }

    let(:ticket_scopes) { { all: { ws: [1], gp: [] } } }
    let(:problem_scopes) { { group: { ws: [2], gp: [10] } } }

    before do
      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with(:ticket, :manage_tickets).and_return(ticket_scopes)
      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with(:problem, :view_problems).and_return(problem_scopes)
      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with(:change, :view_changes).and_return({})
      allow(user).to receive(:privileged_workspaces_groups_by_scope)
        .with(:release, :view_releases).and_return({})
    end

    it 'returns hash with all scope keys' do
      result = instance.send(:fetch_workspace_scopes)
      expect(result.keys).to contain_exactly(:ticket_scopes, :problem_scopes, :change_scopes, :release_scopes)
      expect(result[:ticket_scopes]).to eq(ticket_scopes)
    end
  end

  describe '#add_workspace_condition' do
    subject(:instance) { klass.new(user) }

    before { instance.send(:initialize_query) }

    it 'adds workspace condition when workspace ids present' do
      scopes = { ticket_scopes: { all: { ws: [1], gp: [] } } }
      expect(search_fql_class).to receive(:new).with('taskable_type', "'Helpdesk::Ticket'").and_return(fql_instance)
      allow(fql_instance).to receive(:f_and).and_return(fql_instance)
      allow(fql_instance).to receive(:parenthesize).and_return(fql_instance)
      expect(generic_query_class).to receive(:new).with(
        key: 'workspace_id',
        values: [1],
        all_ids: [1, 2, 3]
      ).and_return(generic_query_instance)
      instance.send(:add_workspace_condition, [:"Helpdesk::Ticket"], scopes)
    end

    it 'skips when no workspace ids' do
      instance.send(:add_workspace_condition, [:"Helpdesk::Ticket"], { ticket_scopes: {} })
      expect(instance.instance_variable_get(:@query)).to be_nil
    end

    context 'with secret groups enabled' do
      let(:scopes) { { ticket_scopes: { all: { ws: [1], gp: [] } } } }

      before do
        allow(account).to receive(:secret_groups_enabled?).and_return(true)
        allow(user).to receive(:unaccessible_group_ids_to_user).and_return([30])
        allow(fql_instance).to receive(:f_and).and_return(fql_instance)
        allow(fql_instance).to receive(:parenthesize).and_return(fql_instance)
        allow(generic_query_class).to receive(:new).and_return(generic_query_instance)
      end

      it 'adds workspace condition' do
        expect(search_fql_class).to receive(:new).with('taskable_type', "'Helpdesk::Ticket'").and_return(fql_instance)
        instance.send(:add_workspace_condition, [:"Helpdesk::Ticket"], scopes)
      end
    end
  end

  describe '#add_owner_condition' do
    it 'adds owner condition to query' do
      instance = klass.new(user)
      instance.send(:initialize_query)
      expect(search_fql_class).to receive(:new).with('owner_id', 123)
      instance.send(:add_owner_condition)
    end
  end

  describe '#add_group_condition' do
    subject(:instance) { klass.new(user) }

    before { instance.send(:initialize_query) }

    it 'does not add condition when group ids empty' do
      instance.send(:add_group_condition, [])
      expect(instance.instance_variable_get(:@query)).to be_nil
    end

    it 'adds group condition when group ids present' do
      expect(group_query_class).to receive(:new).with(key: 'group_id', values: [10, 20])
      instance.send(:add_group_condition, [10, 20])
    end
  end

  describe '#add_taskable_conditions' do
    subject(:instance) { klass.new(user) }

    let(:accessible_modules) { [:"Helpdesk::Ticket", :"Itil::Problem"] }
    let(:scopes) do
      {
        ticket_scopes: { all: { ws: [1], gp: [] }, group: { ws: [], gp: [10] } },
        problem_scopes: { all: { ws: [2], gp: [] } }
      }
    end

    before { instance.send(:initialize_query) }

    it 'builds condition for each accessible module' do
      expect(instance).to receive(:build_taskable_condition).twice.and_call_original
      instance.send(:add_taskable_conditions, accessible_modules, scopes)
    end
  end

  describe '#secret_groups_apply_for_tickets?' do
    subject(:instance) { klass.new(user) }

    let(:ticket_scope) { { all: { ws: [1], gp: [] } } }

    it 'returns true when all conditions met' do
      allow(account).to receive(:secret_groups_enabled?).and_return(true)
      allow(user).to receive(:unaccessible_group_ids_to_user).and_return([30])
      expect(instance.send(:secret_groups_apply_for_tickets?, ticket_scope)).to be true
    end

    it 'returns false when secret groups disabled' do
      allow(account).to receive(:secret_groups_enabled?).and_return(false)
      expect(instance.send(:secret_groups_apply_for_tickets?, ticket_scope)).to be false
    end

    it 'returns falsy when no :all key in scope' do
      allow(account).to receive(:secret_groups_enabled?).and_return(true)
      expect(instance.send(:secret_groups_apply_for_tickets?, { group: {} })).to be_falsy
    end

    it 'returns false when no unaccessible groups' do
      allow(account).to receive(:secret_groups_enabled?).and_return(true)
      allow(user).to receive(:unaccessible_group_ids_to_user).and_return([])
      expect(instance.send(:secret_groups_apply_for_tickets?, ticket_scope)).to be false
    end
  end

  describe '#build_ticket_secret_group_condition' do
    subject(:instance) { klass.new(user) }

    let(:ticket_scope) { { all: { ws: [1, 2], gp: [] } } }

    before do
      allow(user).to receive(:unaccessible_group_ids_to_user).and_return([30])
    end

    it 'returns early when conditions not met' do
      allow(account).to receive(:secret_groups_enabled?).and_return(false)
      expect(fql_instance).not_to receive(:f_and)
      instance.send(:build_ticket_secret_group_condition, fql_instance, ticket_scope, 'parent_group_id')
    end

    it 'adds group condition when conditions met' do
      allow(account).to receive(:secret_groups_enabled?).and_return(true)
      allow(instance).to receive(:calculate_accessible_group_ids).and_return([10, 20])
      allow(instance).to receive(:group_fql).and_return(fql_instance)
      expect(fql_instance).to receive(:f_and)
      instance.send(:build_ticket_secret_group_condition, fql_instance, ticket_scope, 'parent_group_id')
    end
  end

  describe '#ws_fql' do
    it 'builds workspace FQL condition' do
      instance = klass.new(user)
      expect(generic_query_class).to receive(:new).with(
        key: 'workspace_id',
        values: [1, 2],
        all_ids: [1, 2, 3]
      )
      expect(instance.send(:ws_fql, [1, 2])).to eq('workspace_condition')
    end
  end

  describe '#calculate_accessible_group_ids' do
    subject(:instance) { klass.new(user) }

    it 'excludes unaccessible groups' do
      allow(user).to receive(:unaccessible_group_ids_to_user).and_return([30])
      expect(instance.send(:calculate_accessible_group_ids)).to eq([0, 10, 20])
    end

    it 'includes 0 for unassigned groups' do
      allow(user).to receive(:unaccessible_group_ids_to_user).and_return([])
      expect(instance.send(:calculate_accessible_group_ids).first).to eq(0)
    end

    it 'returns all groups plus 0 when no restrictions' do
      allow(user).to receive(:unaccessible_group_ids_to_user).and_return([])
      expect(instance.send(:calculate_accessible_group_ids)).to contain_exactly(0, 10, 20, 30)
    end
  end

  describe '#owner_fql' do
    it 'creates parenthesized FQL with owner_id' do
      instance = klass.new(user)
      expect(search_fql_class).to receive(:new).with('owner_id', 123)
      expect(fql_instance).to receive(:parenthesize)
      instance.send(:owner_fql)
    end
  end

  describe '#group_fql' do
    it 'creates parenthesized FQL from GroupQuery' do
      instance = klass.new(user)
      expect(group_query_class).to receive(:new).with(key: 'group_id', values: [10, 20])
      expect(search_fql_class).to receive(:create_from_query).with('group_condition')
      expect(fql_instance).to receive(:parenthesize)
      instance.send(:group_fql, 'group_id', [10, 20])
    end
  end

  describe '#build_taskable_condition' do
    subject(:instance) { klass.new(user) }

    context 'with workspace and group access' do
      let(:scope) { { all: { ws: [1], gp: [] }, group: { ws: [2], gp: [10, 20] } } }

      before do
        allow(search_fql_class).to receive(:new).and_return(fql_instance)
        allow(group_query_class).to receive(:new).and_return(group_query_instance)
        allow(group_query_instance).to receive(:build_condition).and_return('group_condition')
        allow(search_fql_class).to receive(:create_from_query).and_return(fql_instance)
        or_result = instance_double('Search::Fql')
        allow(fql_instance).to receive(:f_or).and_return(or_result)
        allow(or_result).to receive(:parenthesize).and_return(fql_instance)
      end

      it 'creates condition with taskable_type and combines with OR' do
        expect(search_fql_class).to receive(:new).with('taskable_type', "'Itil::Problem'").and_return(fql_instance)
        expect(search_fql_class).to receive(:new).with('parent_workspace_id', [1]).and_return(fql_instance)
        expect(search_fql_class).to receive(:new).with('parent_workspace_id', [2]).and_return(fql_instance)
        expect(fql_instance).to receive(:f_or).at_least(:once)
        expect(fql_instance).to receive(:parenthesize).at_least(:once)
        expect(fql_instance).to receive(:f_and).at_least(:once).and_return(fql_instance)
        instance.send(:build_taskable_condition, :"Itil::Problem", scope)
      end
    end

    context 'with only workspace access' do
      let(:scope) { { all: { ws: [1], gp: [] } } }

      before do
        allow(search_fql_class).to receive(:new).and_return(fql_instance)
        allow(fql_instance).to receive(:f_and).and_return(fql_instance)
        allow(fql_instance).to receive(:parenthesize).and_return(fql_instance)
      end

      it 'creates condition without OR' do
        expect(search_fql_class).to receive(:new).with('taskable_type', "'Itil::Problem'")
        expect(search_fql_class).to receive(:new).with('parent_workspace_id', [1])
        instance.send(:build_taskable_condition, :"Itil::Problem", scope)
      end
    end

    context 'with only group access' do
      let(:scope) { { group: { ws: [1], gp: [10] } } }

      before do
        allow(search_fql_class).to receive(:new).and_return(fql_instance)
        allow(group_query_class).to receive(:new).and_return(group_query_instance)
        allow(group_query_instance).to receive(:build_condition).and_return('group_condition')
        allow(search_fql_class).to receive(:create_from_query).and_return(fql_instance)
        allow(fql_instance).to receive(:f_and).and_return(fql_instance)
        allow(fql_instance).to receive(:parenthesize).and_return(fql_instance)
      end

      it 'creates condition with parent_group_id' do
        expect(search_fql_class).to receive(:new).with('taskable_type', "'Itil::Problem'").and_return(fql_instance)
        expect(group_query_class).to receive(:new).with(key: 'parent_group_id', values: [10])
        expect(search_fql_class).to receive(:new).with('parent_workspace_id', [1]).and_return(fql_instance)
        instance.send(:build_taskable_condition, :"Itil::Problem", scope)
      end
    end
  end

  describe '#initialize_query' do
    it 'sets query to nil' do
      instance = klass.new(user)
      instance.send(:initialize_query)
      expect(instance.instance_variable_get(:@query)).to be_nil
    end
  end

  describe '#accumulate_query' do
    subject(:instance) { klass.new(user) }

    before { instance.send(:initialize_query) }

    it 'sets query when nil' do
      instance.send(:accumulate_query, fql_instance)
      expect(instance.instance_variable_get(:@query)).to eq(fql_instance)
    end

    it 'combines with OR when query exists' do
      instance.send(:accumulate_query, fql_instance)
      new_fql = instance_double('Search::Fql')
      expect(fql_instance).to receive(:f_or).with(new_fql)
      instance.send(:accumulate_query, new_fql)
    end
  end

  describe '#returnable_query' do
    subject(:instance) { klass.new(user) }

    it 'returns empty FQL when query is nil' do
      instance.send(:initialize_query)
      allow(search_fql_class).to receive(:create_from_query).with('').and_return(fql_instance)
      expect(instance.send(:returnable_query)).to eq(fql_instance)
    end

    it 'returns existing query when present' do
      instance.send(:initialize_query)
      instance.instance_variable_set(:@query, fql_instance)
      expect(instance.send(:returnable_query)).to eq(fql_instance)
    end
  end
end
