# frozen_string_literal: true

require 'spec_helper'

# P0 coverage: PersonalisedColumnsViewsController (lines 70, 137, 138)
# load_personalised_columns: in_workspace(workspace_context_with_fallback)
# build_view: workspace_context_with_fallback, workspace_id assignment
RSpec.describe ListView::Controllers::PersonalisedColumnsViewsController, type: :unit do
  include FactoryBot::Syntax::Methods
  include AccountHelper

  let(:pc_controller_class) do
    Class.new(ListView::Controllers::PersonalisedColumnsViewsController) do
      attr_accessor :params, :current_user, :current_context, :entity_config

      def infer_entity_from_controller
        'journeys.journey_request_activity'
      end

      def cname
        'journey_request_activity'
      end
    end
  end

  let(:account) { create_test_account }
  let(:user) { create(:user, account: account) }
  let(:workspace) do
    ws = instance_double(Workspace, display_id: 1, id: 1)
    allow(ws).to receive(:is_a?).with(Workspace).and_return(true)
    ws
  end
  let(:pc_controller) { pc_controller_class.new }
  let(:pc_entity_config) do
    instance_double(
      ListView::Framework::EntityConfig,
      entity_name: 'journeys.journey_request_activity',
      default_columns: [
        { name: 'activity_name', fixed: true },
        { name: 'activity_type', fixed: false }
      ],
      view_preferences: [:table, :compact],
      ui_preference_field: :journey_request_activity_ui_preference,
      required_feature: :journeys,
      required_privilege: :view_journey_requests
    )
  end

  before do
    account.make_current
    user.make_current
    pc_controller.current_user = user
    pc_controller.entity_config = pc_entity_config
    pc_controller.params = ActionController::Parameters.send(:new, {})
  end

  describe '#load_personalised_columns (line 70)' do
    it 'calls in_workspace with workspace_context_with_fallback' do
      scope = double('scope')
      in_workspace_scope = double('in_workspace_scope')
      allow(scope).to receive(:in_workspace).and_return(in_workspace_scope)
      allow(in_workspace_scope).to receive(:where).with(user_id: user.id).and_return(in_workspace_scope)
      allow(in_workspace_scope).to receive(:first).and_return(nil)

      allow(user).to receive(:safe_send).with('journey_request_activity_personalised_columns_view').and_return(scope)

      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(
        Workspace::PRIMARY_WORKSPACE_DISPLAY_ID => workspace
      )

      pc_controller.send(:load_personalised_columns)

      # Line 70: scope.in_workspace(workspace_context_with_fallback)
      expect(scope).to have_received(:in_workspace).with(workspace)
    end
  end

  describe '#build_view (lines 137, 138)' do
    it 'calls workspace_context_with_fallback and assigns workspace_id when creating new view' do
      new_view = double('PersonalisedColumnsView', :data_set= => nil, :workspace_id= => nil, :filter_type_id= => nil)
      association = double('association')
      allow(association).to receive(:new).and_return(new_view)
      allow(user).to receive(:safe_send).with('journey_request_activity_personalised_columns_view').and_return(association)

      pc_controller.instance_variable_set(:@personalised_columns_view, nil)
      pc_controller.params = ActionController::Parameters.send(:new, 'columns' => { 'activity_name' => 1, 'activity_type' => 2 })

      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(
        Workspace::PRIMARY_WORKSPACE_DISPLAY_ID => workspace
      )

      pc_controller.send(:build_view, { 'activity_name' => 1, 'activity_type' => 2 })

      expect(new_view).to have_received(:workspace_id=).with(workspace.display_id)
    end

    it 'uses workspace from params when workspace_id is passed' do
      new_view = double('PersonalisedColumnsView', :data_set= => nil, :workspace_id= => nil, :filter_type_id= => nil)
      association = double('association')
      allow(association).to receive(:new).and_return(new_view)
      allow(user).to receive(:safe_send).with('journey_request_activity_personalised_columns_view').and_return(association)

      pc_controller.instance_variable_set(:@personalised_columns_view, nil)
      pc_controller.params = ActionController::Parameters.send(:new, 'workspace_id' => '5', 'columns' => { 'activity_name' => 1, 'activity_type' => 2 })
      pc_controller.current_context = workspace

      pc_controller.send(:build_view, { 'activity_name' => 1, 'activity_type' => 2 })

      expect(new_view).to have_received(:workspace_id=).with(workspace.display_id)
    end

    # Covers line 138 FALSE branch: ws_context is NOT a Workspace (e.g., nil)
    # When workspace lookup fails, workspace_context_with_fallback returns nil, skipping workspace_id assignment
    it 'skips workspace_id assignment when ws_context is not a Workspace (line 138 false branch)' do
      new_view = double('PersonalisedColumnsView', :data_set= => nil, :filter_type_id= => nil)
      association = double('association')
      allow(association).to receive(:new).and_return(new_view)
      allow(user).to receive(:safe_send).with('journey_request_activity_personalised_columns_view').and_return(association)

      pc_controller.instance_variable_set(:@personalised_columns_view, nil)
      pc_controller.params = ActionController::Parameters.send(:new, 'columns' => { 'activity_name' => 1, 'activity_type' => 2 })

      # Simulate workspace lookup returning nil (workspace not found in cache)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({})

      # new_view should NOT receive workspace_id= when ws_context is nil
      pc_controller.send(:build_view, { 'activity_name' => 1, 'activity_type' => 2 })

      # Line 138 false branch: ws_context.is_a?(Workspace) is false, so no workspace_id= call
      expect(new_view).not_to have_received(:workspace_id=) if new_view.respond_to?(:workspace_id=)
    end
  end

  describe '#load_personalised_columns with multi_workspace_mode (line 70 branch coverage)' do
    it 'uses GLOBAL workspace in multi_workspace_mode' do
      global_ws = instance_double(Workspace, display_id: 0, id: 0)
      allow(global_ws).to receive(:is_a?).with(Workspace).and_return(true)

      scope = double('scope')
      in_workspace_scope = double('in_workspace_scope')
      allow(scope).to receive(:in_workspace).and_return(in_workspace_scope)
      allow(in_workspace_scope).to receive(:where).with(user_id: user.id).and_return(in_workspace_scope)
      allow(in_workspace_scope).to receive(:first).and_return(nil)

      allow(user).to receive(:safe_send).with('journey_request_activity_personalised_columns_view').and_return(scope)

      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(
        Workspace::GLOBAL_WORKSPACE_DISPLAY_ID => global_ws
      )

      pc_controller.send(:load_personalised_columns)

      expect(scope).to have_received(:in_workspace).with(global_ws)
    end

    it 'uses current_context when workspace_id param is present (line 70 with explicit workspace)' do
      scope = double('scope')
      in_workspace_scope = double('in_workspace_scope')
      allow(scope).to receive(:in_workspace).and_return(in_workspace_scope)
      allow(in_workspace_scope).to receive(:where).with(user_id: user.id).and_return(in_workspace_scope)
      allow(in_workspace_scope).to receive(:first).and_return(nil)

      allow(user).to receive(:safe_send).with('journey_request_activity_personalised_columns_view').and_return(scope)

      pc_controller.params = ActionController::Parameters.send(:new, 'workspace_id' => '3')
      pc_controller.current_context = workspace

      pc_controller.send(:load_personalised_columns)

      expect(scope).to have_received(:in_workspace).with(workspace)
    end
  end
end
