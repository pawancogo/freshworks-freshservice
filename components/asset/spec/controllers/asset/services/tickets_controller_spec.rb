# frozen_string_literal: true


RSpec.describe Asset::Services::TicketsController, type: :controller, v2_controller: true do
  routes { Asset::Engine.routes }
  include TicketHelper
  include Cmdb::CmdbTestHelper
  include WorkspaceHelper
  include RolesHelper
  include UsersHelper
  include GroupHelper
  include ControllerTestHelper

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

  def build_ticket_list(limit, params)
    tickets = []
    limit.times do
      ticket =  build_ticket(params).attributes
      tickets << ticket
    end
    tickets
  end

  def clean_up(agent, role)
    stub_public_api
    agent.delete
    role.delete
  end

  before do
    allow_any_instance_of(Cmdb::Request).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(Cmdb::ConfigItem).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(Role).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(User).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(Agent).to receive(:push_to_central_v2?).and_return(false)
    allow_any_instance_of(Helpdesk::Ticket).to receive(:custom_field_via_cache).and_return({})
  end

  describe '#index' do

    def invoke_api(params)
      stub_private_api
      get :index, controller_params(params)
    end

    shared_examples 'filter_ticket_association' do |context, privilege_list, status, params, expected_count = nil|
      it "#{context}" do
        user_info = set_up_agent(privilege_list)
        params[:id] = @item.display_id
        invoke_api(params)
        expect(response).to have_http_status(status)
        if expected_count
          response_hash = JSON.parse(response.body)
          expect(response_hash['tickets'].count).to eq(expected_count)
        end
      ensure
        clean_up(user_info[:user], user_info[:role])
      end
    end

    describe '#404 cases' do
      before_all do
        start_id = @account.config_items.last&.id || 0
        start_display_id = @account.config_items.last&.display_id || 0
        config_item = build_config_item({ci_type_id: @account.ci_types.consumable.id, roots_ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable], requester_id: @agent.id,  id: start_id + 1, display_id: start_display_id + 1}).attributes
        Cmdb::ConfigItem.import([config_item])
        @item = @account.config_items.where("id > #{start_id}").first
      end

      include_examples 'filter_ticket_association',
                       'should throw 404 when invoked with invalid service id',
                       [:view_ci],
                       :not_found,
                       {
                         filter: 'all_tickets',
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

      include_examples 'filter_ticket_association',
                       'should not throw 404 on invocation',
                       [:view_ci],
                       :ok,
                       {
                         filter: 'all_tickets',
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
        tickets = []
        start_id = @account.tickets.last&.id || 0
        tickets = tickets | build_ticket_list(2, {workspace_id: @primary_ws.display_id, status: 3, priority: 3, created_at: Time.zone.today.prev_month(3), updated_at:  Time.zone.today.prev_month(2)})
        tickets = tickets | build_ticket_list(2, {workspace_id: @primary_ws.display_id, status: 2, priority: 4, created_at: Time.zone.today.prev_month(2), updated_at:  Time.zone.today.prev_month(1)})
        tickets = tickets | build_ticket_list(2, {workspace_id: @primary_ws.display_id, status: 2, priority: 4, created_at: Time.zone.today.prev_month(1), updated_at: Time.zone.today})
        tickets = tickets | build_ticket_list(2, {workspace_id: @primary_ws.display_id, status: 4, priority: 2, created_at: Time.zone.today.prev_month(1), updated_at: Time.zone.today})
        Helpdesk::Ticket.import(tickets)
        tickets_ids = @account.tickets.where("id > #{start_id}").ids
        @item = create_service_config_item
        tickets_ids.each do |ticket_id|
          @item.cmdb_impacted_service_requests.create(requestable_id: ticket_id, requestable_type: 'Helpdesk::Ticket')
        end
      end

      include_examples 'filter_ticket_association',
                       'should throw 403 when invoked without valid privilege',
                       [:view_tickets],
                       :forbidden,
                       {
                         filter: 'all_tickets',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1'
                       },
                       nil

      include_examples 'filter_ticket_association',
                       'should return all associated tickets across workspaces',
                       [:view_ci],
                       :ok,
                       {
                         filter: 'all_tickets',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1',
                         query_hash: '[]'
                       },
                       8

      include_examples 'filter_ticket_association',
                       'should return all unresolved tickets created in the last 2 months irrespective of workspace',
                       [:view_ci],
                       :ok,
                       {
                         filter: 'unresolved',
                         order_by: 'created_at',
                         order_type: 'desc',
                         page: '1',
                         query_hash: '[{"value":["0"],"condition":"status","operator":"is_in","type":"default"}, {"condition":"created_at","operator":"is_greater_than","value":"two_months"}]'
                       },
                       2
    end
  end
end
