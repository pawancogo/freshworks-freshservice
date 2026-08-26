# frozen_string_literal: true

RSpec.describe 'Workspace::Services::PublicInterface', type: :unit do
  # Provide minimal ActiveSupport-style try to doubles/objects
  unless Object.method_defined?(:try)
    class Object
      def try(method_name, *args, &block)
        respond_to?(method_name) ? public_send(method_name, *args, &block) : nil
      end
    end
  end

  # Ensure correct namespace exists before requiring the implementation
  Object.const_set('Workspace', Class.new) unless Object.const_defined?('Workspace')
  Workspace.const_set('Services', Module.new) unless Workspace.const_defined?('Services')
  require "#{ROOT}/lib/workspace/services/public_interface"

  let(:klass) { Workspace::Services::PublicInterface }
  subject(:service) { klass.new }

  let(:account) { double('Account') }
  let(:workspaces_cache) { double('WorkspacesCache') }

  before do
    stub_const('Account', Class.new) unless defined?(Account)
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#active_workspaces_for_admin' do
    context 'when current workspace is global' do
      it 'returns non-archived workspace display_ids from cache' do
        current_workspace = double('Workspace', global_workspace?: true)
        allow(Workspace).to receive(:current).and_return(current_workspace)

        # Stub cache query chain: where.not(...).pluck(:display_id)
        allow(account).to receive(:workspaces_from_cache).and_return(workspaces_cache)
        relation_where = double('RelationWhere')
        relation_not = double('RelationNot')
        allow(workspaces_cache).to receive(:where).and_return(relation_where)
        allow(relation_where).to receive(:not).with(state: anything).and_return(relation_not)
        allow(relation_not).to receive(:pluck).with(:display_id).and_return([1, 2, 3])

        stub_const('Workspace::WORKSPACE_STATE', { archived: 3 }) unless defined?(Workspace::WORKSPACE_STATE)

        expect(service.active_workspaces_for_admin).to eq([1, 2, 3])
      end
    end

    context 'when current workspace is not global' do
      it 'returns [global_workspace.display_id, current_workspace.display_id] compacted' do
        current_workspace = double('Workspace', global_workspace?: false, display_id: 10)
        allow(Workspace).to receive(:current).and_return(current_workspace)

        allow(account).to receive(:workspaces_from_cache).and_return(workspaces_cache)
        allow(workspaces_cache).to receive(:find_by).with(display_id: anything).and_return(double('GlobalWS', display_id: 1))
        stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 1) unless defined?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

        expect(service.active_workspaces_for_admin).to eq([1, 10])
      end

      it 'compacts nils if any part is missing' do
        current_workspace = double('Workspace', global_workspace?: false, display_id: nil)
        allow(Workspace).to receive(:current).and_return(current_workspace)
        allow(account).to receive(:workspaces_from_cache).and_return(workspaces_cache)
        allow(workspaces_cache).to receive(:find_by).with(display_id: anything).and_return(nil)
        stub_const('Workspace::GLOBAL_WORKSPACE_DISPLAY_ID', 1) unless defined?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

        expect(service.active_workspaces_for_admin).to eq([])
      end
    end
  end

  describe '#load_multiple_workspaces' do
    it 'returns workspaces from cache filtered by display_id' do
      allow(account).to receive(:workspaces_from_cache).and_return(workspaces_cache)
      expect(workspaces_cache).to receive(:where).with(display_id: [1, 2]).and_return(:rel)
      expect(service.load_multiple_workspaces(workspace_ids: [1, 2])).to eq(:rel)
    end
  end

  describe '#workspace_choices_for_business_rules' do
    let(:user_interface) { instance_double('Users::Services::PublicInterface') }
    let(:user_interface_class) { class_double('Users::Services::PublicInterface') }
    let(:workspaces_relation) { double('WorkspacesRelation') }
    let(:visible_relation) { double('VisibleRelation') }
    let(:where_not_relation) { double('WhereNotRelation') }
    let(:workspace1) { double('Workspace1', display_id: 1, name: 'Workspace 1') }
    let(:workspace2) { double('Workspace2', display_id: 2, name: 'Workspace 2') }
    let(:unaccessible_ids) { [3, 4] }

    before do
      stub_const('Users::Services::PublicInterface', user_interface_class)
      allow(user_interface_class).to receive(:new).and_return(user_interface)
      allow(account).to receive(:workspaces).and_return(workspaces_relation)
      allow(workspaces_relation).to receive(:visible).and_return(visible_relation)
      stub_const('RailsFullSanitizer', Class.new)
      allow(RailsFullSanitizer).to receive(:sanitize) { |arg| arg }
      # Stub Workspace.fetch_non_business_workspaces if Workspace is defined
      allow(Workspace).to receive(:fetch_non_business_workspaces).and_return([]) if defined?(Workspace)
    end

    context 'when filter_type is nil' do
      it 'calls visible_workspaces and filters out unaccessible workspace_ids' do
        allow(user_interface).to receive(:unaccessible_workspace_ids).and_return(unaccessible_ids)
        # Mock the chain: visible_workspaces.where.not(display_id: ...)
        allow(visible_relation).to receive(:where).and_return(visible_relation)
        allow(visible_relation).to receive(:not).with(display_id: unaccessible_ids).and_return(where_not_relation)
        allow(where_not_relation).to receive(:each_with_object).with({}).and_return({ 1 => 'Workspace 1', 2 => 'Workspace 2' })

        result = service.workspace_choices_for_business_rules

        expect(workspaces_relation).to have_received(:visible)
        expect(visible_relation).to have_received(:where)
        expect(visible_relation).to have_received(:not).with(display_id: unaccessible_ids)
        expect(result).to eq({ 1 => 'Workspace 1', 2 => 'Workspace 2' })
      end

      it 'creates new Users::Services::PublicInterface instance' do
        allow(user_interface).to receive(:unaccessible_workspace_ids).and_return([])
        allow(visible_relation).to receive(:where).and_return(visible_relation)
        allow(visible_relation).to receive(:not).with(display_id: []).and_return(where_not_relation)
        allow(where_not_relation).to receive(:each_with_object).with({}).and_return({ 1 => 'Workspace 1' })

        service.workspace_choices_for_business_rules

        expect(user_interface_class).to have_received(:new)
      end

      it 'calls unaccessible_workspace_ids on user_interface' do
        allow(user_interface).to receive(:unaccessible_workspace_ids).and_return([])
        allow(visible_relation).to receive(:where).and_return(visible_relation)
        allow(visible_relation).to receive(:not).with(display_id: []).and_return(where_not_relation)
        allow(where_not_relation).to receive(:each_with_object).with({}).and_return({ 1 => 'Workspace 1' })

        service.workspace_choices_for_business_rules

        expect(user_interface).to have_received(:unaccessible_workspace_ids)
      end

      it 'sanitizes workspace names using RailsFullSanitizer' do
        allow(user_interface).to receive(:unaccessible_workspace_ids).and_return([])
        allow(visible_relation).to receive(:where).and_return(visible_relation)
        allow(visible_relation).to receive(:not).with(display_id: []).and_return(where_not_relation)
        allow(RailsFullSanitizer).to receive(:sanitize).with('Workspace 1').and_return('Sanitized Workspace 1')
        allow(where_not_relation).to receive(:each_with_object).with({}).and_yield(workspace1, {}).and_return({ 1 => 'Sanitized Workspace 1' })

        result = service.workspace_choices_for_business_rules

        expect(RailsFullSanitizer).to have_received(:sanitize).with('Workspace 1')
        expect(result).to eq({ 1 => 'Sanitized Workspace 1' })
      end

      it 'builds hash with display_id as key and sanitized name as value' do
        allow(user_interface).to receive(:unaccessible_workspace_ids).and_return([])
        allow(visible_relation).to receive(:where).and_return(visible_relation)
        allow(visible_relation).to receive(:not).with(display_id: []).and_return(where_not_relation)
        allow(RailsFullSanitizer).to receive(:sanitize).with('Workspace 1').and_return('Workspace 1')
        allow(RailsFullSanitizer).to receive(:sanitize).with('Workspace 2').and_return('Workspace 2')
        allow(where_not_relation).to receive(:each_with_object).with({}).and_yield(workspace1, {}).and_yield(workspace2, { 1 => 'Workspace 1' }).and_return({ 1 => 'Workspace 1', 2 => 'Workspace 2' })

        result = service.workspace_choices_for_business_rules

        expect(result).to eq({ 1 => 'Workspace 1', 2 => 'Workspace 2' })
      end
    end

    context 'when filter_type is :non_business_workspaces' do
      it 'calls non_business_workspaces to filter workspaces' do
        filtered_workspaces = [workspace1]
        allow(user_interface).to receive(:unaccessible_workspace_ids).and_return([])
        allow(visible_relation).to receive(:where).and_return(visible_relation)
        allow(visible_relation).to receive(:not).with(display_id: []).and_return(where_not_relation)
        allow(Workspace).to receive(:fetch_non_business_workspaces).with(where_not_relation).and_return(filtered_workspaces)
        allow(filtered_workspaces).to receive(:each_with_object).with({}).and_return({ 1 => 'Workspace 1' })

        result = service.workspace_choices_for_business_rules(filter_type: :non_business_workspaces)

        expect(Workspace).to have_received(:fetch_non_business_workspaces).with(where_not_relation)
        expect(result).to eq({ 1 => 'Workspace 1' })
      end

      it 'filters non-business workspaces after filtering unaccessible ones' do
        filtered_workspaces = [workspace1]
        allow(user_interface).to receive(:unaccessible_workspace_ids).and_return([4])
        allow(visible_relation).to receive(:where).and_return(visible_relation)
        allow(visible_relation).to receive(:not).with(display_id: [4]).and_return(where_not_relation)
        allow(Workspace).to receive(:fetch_non_business_workspaces).with(where_not_relation).and_return(filtered_workspaces)
        allow(filtered_workspaces).to receive(:each_with_object).with({}).and_return({ 1 => 'Workspace 1' })

        result = service.workspace_choices_for_business_rules(filter_type: :non_business_workspaces)

        expect(result).to eq({ 1 => 'Workspace 1' })
      end
    end
  end

end
