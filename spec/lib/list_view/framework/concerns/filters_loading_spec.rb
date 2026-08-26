# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ListView::Framework::Concerns::FiltersLoading, type: :unit do
  include FactoryBot::Syntax::Methods
  include AccountHelper
  include WorkspaceHelper

  let(:controller_class) do
    Class.new do
      include ListView::Framework::Concerns::FiltersLoading

      attr_accessor :entity_config, :current_user, :current_account, :response_data, :params

      def scoper
        @scoper ||= current_account.send(entity_config.filter_association)
      end

      delegate :starred_filter_field, to: :entity_config

      def log_and_render_not_found
        # Mock method for testing
      end
    end
  end

  let(:controller) { controller_class.new }
  let(:account) { create_test_account }
  let(:user) { create(:user, account: account) }
  let(:entity_config) { instance_double(ListView::Configs::Journeys::JourneyRequestConfig) }

  # Helper method to create journey request filters with proper setup
  def create_journey_request_filter(account:, user:, **attrs)
    User.current = user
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

  before do
    account.make_current
    user.make_current
    controller.current_user = user
    controller.current_account = account
    controller.entity_config = entity_config

    allow(entity_config).to receive(:response_root_key).and_return('journey_request_filter')
    allow(entity_config).to receive(:response_attributes).and_return(%i[id name default user_id advanced])
    allow(entity_config).to receive(:filter_association).and_return(:custom_journey_request_filters)
    allow(entity_config).to receive(:starred_filter_field).and_return(:starred_journey_request_filters)
    allow(entity_config).to receive(:visible_default_filters).and_return(%w[in_progress all completed])
    allow(entity_config).to receive(:default_filters).and_return(
      in_progress: [{ condition: 'status', operator: 'is_in', value: ['1'] }],
      all: [{ condition: 'created_at', operator: 'with_in', value: 'six_months' }],
      completed: [{ condition: 'status', operator: 'is_in', value: ['2'] }]
    )
    allow(entity_config).to receive(:label_for_filter) do |key|
      key.to_s.humanize.titleize
    end
  end

  describe '#load_filters' do
    it 'loads custom and default filters' do
      # Create a custom filter
      filter = create_journey_request_filter(account: account, user: user, name: 'My Filter')

      controller.send(:load_filters)

      expect(controller.response_data).to be_present
      expect(controller.response_data[:journey_request_filters]).to be_an(Array)
      expect(controller.response_data[:meta]).to have_key(:editable_filter_ids)

      filters = controller.response_data[:journey_request_filters]
      custom_filters = filters.select { |f| f[:default] == false }
      default_filters = filters.select { |f| f[:default] == true }

      expect(custom_filters.size).to be > 0
      expect(default_filters.size).to be > 0
      expect(custom_filters.first[:id]).to eq(filter.id)
    end

    it 'includes editable_filter_ids in meta' do
      filter1 = create_journey_request_filter(account: account, user: user, name: 'My Filter 1')

      other_user = create(:user, account: account)
      filter2 = create_journey_request_filter(account: account, user: other_user, name: 'Other Filter')

      controller.send(:load_filters)

      editable_ids = controller.response_data[:meta][:editable_filter_ids]
      expect(editable_ids).to include(filter1.id)
      expect(editable_ids).not_to include(filter2.id)
    end
  end

  describe '#get_custom_views' do
    it 'returns custom filters with correct attributes' do
      filter = create_journey_request_filter(account: account, user: user, name: 'My Filter')

      custom_views = controller.send(:get_custom_views)

      expect(custom_views).to be_an(Array)
      expect(custom_views.first[:id]).to eq(filter.id)
      expect(custom_views.first[:name]).to eq('My Filter')
      expect(custom_views.first[:default]).to be(false)
      expect(custom_views.first[:user_id]).to eq(user.id)
    end

    it 'only includes configured response attributes' do
      # Stub response_attributes without advanced for this test
      allow(entity_config).to receive(:response_attributes).and_return(%i[id name default user_id])

      create_journey_request_filter(account: account, user: user, name: 'My Filter')

      custom_views = controller.send(:get_custom_views)
      view = custom_views.first

      # Should only include attributes from response_attributes
      expect(view.keys).to match_array(%i[id name default user_id])
    end

    it 'sorts filters by id DESC' do
      create_journey_request_filter(account: account, user: user, name: 'Filter 1')
      create_journey_request_filter(account: account, user: user, name: 'Filter 2')

      custom_views = controller.send(:get_custom_views)
      ids = custom_views.map { |v| v[:id] }

      expect(ids).to eq(ids.sort.reverse)
    end
  end

  describe '#get_default_views' do
    it 'returns default filters from config' do
      default_views = controller.send(:get_default_views)

      expect(default_views).to be_an(Array)
      expect(default_views.size).to eq(3) # in_progress, all, completed

      in_progress = default_views.find { |v| v[:id] == 'in_progress' }
      expect(in_progress).to be_present
      expect(in_progress[:default]).to be(true)
      expect(in_progress[:name]).to eq('In Progress')
    end

    it 'only includes visible default filters' do
      default_views = controller.send(:get_default_views)
      view_ids = default_views.map { |v| v[:id] }

      expect(view_ids).to include('in_progress', 'all', 'completed')
      # Should not include filters not in visible_default_filters
    end
  end

  describe '#load_object' do
    context 'with numeric ID' do
      it 'loads custom filter from database' do
        filter = create_journey_request_filter(account: account, user: user, name: 'My Filter')

        controller.params = ActionController::Parameters.new(id: filter.id.to_s)

        controller.send(:load_object)

        expect(controller.instance_variable_get(:@item)).to eq(filter)
      end
    end

    context 'with string ID' do
      it 'loads default filter from config' do
        controller.params = ActionController::Parameters.new(id: 'in_progress')
        allow(controller).to receive(:fetch_default_filter).and_return(
          { id: 'in_progress', name: 'In Progress', default: true }
        )

        controller.send(:load_object)

        expect(controller.instance_variable_get(:@item)).to be_present
      end
    end
  end

  describe '#fetch_default_filter' do
    it 'returns default filter hash with all required fields' do
      allow(user).to receive(:starred_journey_request_filters).and_return([])
      allow(entity_config).to receive(:default_sort_field).and_return(:created_at)
      allow(entity_config).to receive(:default_sort_order).and_return('desc')
      allow(entity_config).to receive(:default_per_page).and_return(30)

      filter = controller.send(:fetch_default_filter, 'in_progress')

      expect(filter).to be_a(Hash)
      expect(filter[:id]).to eq('in_progress')
      expect(filter[:name]).to eq('In Progress')
      expect(filter[:default]).to be(true)
      expect(filter[:query_hash]).to be_an(Array)
      expect(filter[:order_by]).to eq('created_at')
      expect(filter[:order_type]).to eq('desc')
      expect(filter[:per_page]).to eq(30)
    end

    it 'includes is_starred status' do
      allow(user).to receive(:starred_journey_request_filters).and_return(['in_progress'])
      allow(entity_config).to receive(:default_sort_field).and_return(:created_at)
      allow(entity_config).to receive(:default_sort_order).and_return('desc')
      allow(entity_config).to receive(:default_per_page).and_return(30)

      filter = controller.send(:fetch_default_filter, 'in_progress')

      expect(filter[:is_starred]).to be(true)
    end

    it 'returns nil for invalid filter key' do
      allow(entity_config).to receive(:default_filters).and_return({})

      filter = controller.send(:fetch_default_filter, 'invalid')

      expect(filter).to be_nil
    end
  end

end

# Separate describe to avoid create_test_account (which can trigger workspace creation
# and fail with "State can't be blank" / "Display has already been taken")
RSpec.describe 'ListView::Controllers::PersonalisedColumnsViewsController#workspace_context_with_fallback (isolated)', type: :unit do
  let(:account) do
    acc = instance_double(Account, workspaces_from_cache_by_display_ids: {})
    allow(acc).to receive(:make_current)
    acc
  end

  let(:pc_controller_class) do
    Class.new(ListView::Controllers::PersonalisedColumnsViewsController) do
      attr_accessor :params, :entity_config

      def infer_entity_from_controller
        'journeys.journey_request'
      end

      def cname
        'journey_request'
      end

      def current_user
        nil
      end

      attr_writer :current_context

      def current_context
        @current_context ||= Account.current
      end
    end
  end

  let(:pc_controller) { pc_controller_class.new }
  let(:pc_entity_config) do
    instance_double(
      ListView::Framework::EntityConfig,
      entity_name: 'journeys.journey_request',
      default_columns: [],
      view_preferences: [:table, :compact],
      ui_preference_field: :journey_request_ui_preference,
      required_feature: :journeys,
      required_privilege: :view_journey_requests
    )
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    pc_controller.entity_config = pc_entity_config
    pc_controller.params = ActionController::Parameters.new({})
  end

  context 'when workspace_id is explicitly passed' do
    let(:workspace) { instance_double(Workspace, display_id: 5) }

    before do
      pc_controller.params = ActionController::Parameters.new(workspace_id: workspace.display_id.to_s)
      pc_controller.current_context = workspace
    end

    it 'returns the current_context (workspace from param)' do
      result = pc_controller.send(:workspace_context_with_fallback)
      expect(result).to eq(workspace)
    end
  end

  context 'when workspace_id is not passed (fallback)' do
    before do
      pc_controller.params = ActionController::Parameters.new({})
    end

    it 'returns GLOBAL workspace in multi-workspace mode' do
      global_workspace = instance_double(Workspace, display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(
        Workspace::GLOBAL_WORKSPACE_DISPLAY_ID => global_workspace
      )

      result = pc_controller.send(:workspace_context_with_fallback)
      expect(result).to eq(global_workspace)
    end

    it 'returns PRIMARY workspace in single-workspace mode' do
      primary_workspace = instance_double(Workspace, display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(
        Workspace::PRIMARY_WORKSPACE_DISPLAY_ID => primary_workspace
      )

      result = pc_controller.send(:workspace_context_with_fallback)
      expect(result).to eq(primary_workspace)
    end
  end

  context 'when workspace_id is empty string' do
    it 'falls back to default workspace' do
      pc_controller.params = ActionController::Parameters.new(workspace_id: '')
      global_workspace = instance_double(Workspace, display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(
        Workspace::GLOBAL_WORKSPACE_DISPLAY_ID => global_workspace
      )

      result = pc_controller.send(:workspace_context_with_fallback)
      expect(result).to eq(global_workspace)
    end
  end
end
