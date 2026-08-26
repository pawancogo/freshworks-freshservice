# frozen_string_literal: true


RSpec.describe Asset::Services::ChangesController, type: :controller, v2_controller: true do
  routes { Asset::Engine.routes }
  include Cmdb::CmdbTestHelper
  include WorkspaceHelper
  include RolesHelper
  include UsersHelper
  include GroupHelper
  include ControllerTestHelper
  include(Itil::ChangeHelper)

  setup :activate_authlogic

  def set_up_agent(privileae_list)
    @primary_ws = Workspace.primary_workspace.make_current
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: privileae_list)
    ws_info = {
      workspace_info: [
        { workspace_id: @primary_ws.display_id, observer_of: [], member_of: [@group.id], roles: [{ role_id: test_role.id, role_type: 2  }] }
      ]
    }
    user = add_test_esm_agent(@account, ws_info)
    login_as(user)
    { user: user, role: test_role }
  end

  def build_change_list(limit, status, created_at, updated_at, workspace_id = Workspace.primary_workspace_display_id)
    changes = []
    limit.times do
      change =  build_change(change_params(status, created_at, updated_at, workspace_id)).attributes
      changes << change
    end
    changes
  end

  def change_params(status, created_at, updated_at, workspace_id = Workspace.primary_workspace_display_id)
    subject = Faker::Lorem.words(number: 10).join(' ')
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id], workspace_id: Workspace.primary_workspace_display_id)
    params_hash = { subject: subject, priority: 1, status: status, change_type: 1, impact: 1, risk: 1, planned_start_date: '2030-01-10T00:00:00Z', requester_id: @agent.id,
                    planned_end_date: '2030-10-11T00:00:00Z', group_id: @create_group.id, created_at: created_at, updated_at: updated_at }
    params_hash[:workspace_id] = workspace_id if workspace_id.present?
    params_hash
  end

  def clean_up(agent, role)
    stub_public_api
    agent.delete
    role.delete
  end

  before do
    allow_any_instance_of(Cmdb::Request).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(Itil::Change).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(Cmdb::ConfigItem).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(Role).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(User).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(Agent).to receive(:push_to_central_v2?).and_return(false)
  end

  describe '#index' do

    def invoke_api(params)
      stub_private_api
      get :index, controller_params(params)
    end

    shared_examples 'filter_change_association' do |context, privilege_list, status, params, expected_count = nil|
      it "#{context}" do
        user_info = set_up_agent(privilege_list)
        params[:id] = @item.display_id
        invoke_api(params)
        expect(response).to have_http_status(status)
        if expected_count
          response_hash = JSON.parse(response.body)
          expect(response_hash['changes'].count).to eq(expected_count)
        end
      ensure
        clean_up(user_info[:user], user_info[:role])
      end
    end

    describe '#404' do
      before_all do
        start_id = @account.config_items.last&.id || 0
        start_display_id = @account.config_items.last&.display_id || 0
        config_item = build_config_item({ci_type_id: @account.ci_types.consumable.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable], requester_id: @agent.id,  id: start_id + 1, display_id: start_display_id + 1}).attributes
        Cmdb::ConfigItem.import([config_item])
        @item = @account.config_items.where("id > #{start_id}").first
      end

      include_examples 'filter_change_association',
                       'should throw 404 when an invalid invoked with invalid service id',
                       [:view_ci],
                       :not_found, {
                         filter_name: 'all',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1'
                       }
    end

    describe '#trashed ci' do
      before do
        start_id = @account.config_items.last&.id || 0
        start_display_id = @account.config_items.last&.display_id || 0
        config_item = build_config_item({ci_type_id: @account.ci_types.services.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id,  id: start_id + 1, display_id: start_display_id + 1, deleted: true}).attributes
        Cmdb::ConfigItem.import([config_item])
        @item = @account.config_items.where("id > #{start_id}").first
      end

      include_examples 'filter_change_association',
                       'should not throw 404 on invocation',
                       [:view_ci],
                       :ok,
                       {
                         filter_name: 'all',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1'
                       }
    end

    describe '#Esm cases' do
      def create_service_config_item
        start_id = @account.config_items.last&.id || 0
        start_display_id = @account.config_items.last&.display_id || 0
        item = build_config_item({ci_type_id: @account.ci_types.services.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id,  id: start_id + 1, display_id: start_display_id + 1}).attributes
        Cmdb::ConfigItem.import([item])
        @account.config_items.where("id > #{start_id}").first
      end

      before_all do
        @primary_ws = Workspace.primary_workspace.make_current
        @global_ws  = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @group = create_group(@account, workspace_id: @primary_ws.display_id)
        @new_ws = Workspace.primary_workspace
        changes = []
        start_id = @account.itil_changes.last.id
        changes = changes | build_change_list(2, Itil::ChangeConstants::APPROVAL, Time.zone.today.prev_month(3), Time.zone.today.prev_month(2))
        changes = changes | build_change_list(2, Itil::ChangeConstants::PLANNING, Time.zone.today.prev_month(2), Time.zone.today.prev_month(1))
        changes = changes | build_change_list(2, Itil::ChangeConstants::OPEN, Time.zone.today.prev_month(1), Time.zone.today)
        changes = changes | build_change_list(2, Itil::ChangeConstants::CLOSED, Time.zone.today.prev_month(1), Time.zone.today)
        Itil::Change.import(changes)
        change_ids = @account.itil_changes.where("id > #{start_id}").ids
        @item = create_service_config_item
        change_ids.each do |change_id|
          @item.cmdb_impacted_service_requests.create(requestable_id: change_id, requestable_type: 'Itil::Change')
        end
      end

      include_examples 'filter_change_association',
                       'should return 403 when invoked without view_ci privilege',
                       [:view_tickets],
                       :forbidden,
                       {
                         filter_name: 'all',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1',
                         workspace_id: Workspace.primary_workspace_display_id
                       }

      include_examples 'filter_change_association',
                       'should return 403 when invoked without valid privilege',
                       [:view_tickets],
                       :forbidden,
                       {
                         filter_name: 'all',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1',
                         workspace_id: Workspace.primary_workspace_display_id
                       },
                       nil

      include_examples 'filter_change_association',
                       'should return all unresolved changes',
                       [:view_ci],
                       :ok,
                       {
                         filter_name: 'unresolved',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1',
                         per_page: '2',
                         data_hash: '[]',
                         workspace_id: Workspace.primary_workspace_display_id
                       }, 2


      include_examples 'filter_change_association',
                       'should return all changes across all workspaces when invoked with valid privilege',
                       [:view_ci],
                       :ok,
                       {
                         filter_name: 'unresolved',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1',
                         per_page: '2',
                         data_hash: '[]'
                       },
                       2
    end

    describe '#Esm cases' do
      def create_service_config_item
        start_id = @account.config_items.last&.id || 0
        start_display_id = @account.config_items.last&.display_id || 0
        item = build_config_item({ci_type_id: @account.ci_types.services.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:services], requester_id: @agent.id,  id: start_id + 1, display_id: start_display_id + 1}).attributes
        Cmdb::ConfigItem.import([item])
        @account.config_items.where("id > #{start_id}").first
      end

      before_all do
        @primary_ws = Workspace.primary_workspace
        @global_ws  = Account.current.workspaces.where({template_type: Workspace::TEMPLATE_TYPE[:global], display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).first
        @group = create_group(@account, workspace_id: @primary_ws.display_id)
        @new_ws = create_workspaces
        changes = []
        start_id = @account.itil_changes.last.id
        changes = changes | build_change_list(2, Itil::ChangeConstants::APPROVAL, Time.zone.today.prev_month(3), Time.zone.today.prev_month(2))
        changes = changes | build_change_list(2, Itil::ChangeConstants::PLANNING, Time.zone.today.prev_month(2), Time.zone.today.prev_month(1))
        changes = changes | build_change_list(2, Itil::ChangeConstants::OPEN, Time.zone.today.prev_month(1), Time.zone.today)
        changes = changes | build_change_list(2, Itil::ChangeConstants::CLOSED, Time.zone.today.prev_month(1), Time.zone.today)
        Itil::Change.import(changes)
        change_ids = @account.itil_changes.where("id > #{start_id}").ids
        @item = create_service_config_item
        change_ids.each do |change_id|
          @item.cmdb_impacted_service_requests.create( requestable_id: change_id, requestable_type: 'Itil::Change')
        end
      end

      include_examples 'filter_change_association',
                       'should return 403 when invoked without valid privilege',
                       [:view_tickets],
                       :forbidden,
                       {
                         filter_name: 'all',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1',
                         workspace_id: Workspace.primary_workspace_display_id
                       }, nil

      include_examples 'filter_change_association',
                       'should return all unresolved changes updated in last 30 days',
                       [:view_tickets],
                       :forbidden,
                       {
                         filter_name: 'unresolved',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1',
                         per_page: '2',
                         data_hash: '[{"condition":"updated_at","operator": "is","value":"in_the_last_one_month"}]',
                         workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
                       },
                       nil

      include_examples 'filter_change_association',
                       'should return all unresolved changes in the last 2 months',
                       [:view_tickets],
                       :forbidden,
                       {
                         filter_name: 'unresolved',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1',
                         data_hash: '[{"condition":"created_at","operator":"is_greater_than","value":"two_months"}]',
                         workspace_id: Workspace.primary_workspace_display_id
                       },
                       nil
    end
  end
end
