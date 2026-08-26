# frozen_string_literal: true
# Extracted show examples from changes_controller_spec.rb to keep that file under the 60s threshold.

require_relative('../../../spec/spec_helper')
require(Rails.root.join('spec/support/itil/admin_helper.rb'))
require(Rails.root.join('components/itil/spec/helpers/itil/pcr_advanced_export_helper.rb'))
require_relative 'shared_examples_changes_controller_spec.rb'

RSpec.describe Change::ChangesController, type: :controller, v2_controller: true do
  routes { Change::Engine.routes }
  include(Change::ChangesTestHelper)
  include(JsonPattern)
  include(Itil::AdminHelper)
  include(StateFlowsHelper)
  include(SearchStubHelper)
  include(AttachmentHelper)
  include(Cmdb::CmdbTestHelper)
  include(WorkloadHelper)
  include WorkspaceHelper
  include ::WorkspacesHelper
  include Itil::AdminHelper
  include ::Itil::ItilModuleHelper
  include ::Itil::ProblemHelper
  include ::Itil::ReleaseHelper
  include Itil::ChangeHelper
  include ::TicketHelper
  include AccountHelper
  include Itil::ModulesAssociationHelper
  include StateFlowHelper
  include ::Itil::FilterHelper
  include ::Itil::PcrAdvancedExportHelper
  include Itil::ApprovalsMicroserviceHelper
  include ::Utils::Freshquery
  include ::Itil::BoLegoHelper
  include BusinessRulesHelper

  let_it_be(:change_access_agent) do
    test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_ci view_changes manage_changes delete_changes edit_changes move_changes])
    primary_workspace = Workspace.primary_workspace
    ws_info = {
      workspace_info: [
        { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] },
        { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2 }] }
      ]
    }
    add_test_esm_agent(@account, ws_info)
  end

  setup :activate_authlogic

  before do
    setup
    Sidekiq::Worker.clear_all
    log_in(change_access_agent)
    allow_any_instance_of(described_class).to receive(:api_current_user).and_return(change_access_agent)
  end

  def wrap_cname(params)
    { change: params }
  end

  def change
    change = (Itil::Change.last or create_change(change_params))
    change
  end

  def change_params
    subject = Faker::Lorem.words(number: 10).join(' ')
    description = Faker::Lorem.paragraph
    email = Faker::Internet.email
    @create_group ||= create_group_with_agents(@account, agent_list: [@agent.id])
    params_hash = { email: email, description: description, subject: subject,
                    priority: 1, status: 1, change_type: 1, impact: 1, risk: 1, planned_start_date: '2018-01-10T00:00:00Z', agent_id: @agent.id,
                    planned_end_date: '2018-01-11T00:00:00Z', group_id: @create_group.id }
    params_hash
  end

  describe '#show' do
    context 'private' do
      before(:each) do
        stub_private_api
      end

      it 'calls build_show_response and renders when response_data is present' do
        get :show, controller_params({ id: change.display_id, type: 'CHANGE' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to have_key('change')
      end

      it 'does not call render_show_response or populate_initiating_change_meta when response_data is blank' do
        allow(controller).to receive(:build_show_response) { controller.instance_variable_set(:@response_data, nil) }
        allow(controller).to receive(:render_show_response)
        allow(controller).to receive(:populate_initiating_change_meta)
        allow(controller).to receive(:render)

        get :show, controller_params({ id: change.display_id, type: 'CHANGE' })

        expect(controller).not_to have_received(:render_show_response)
        expect(controller).not_to have_received(:populate_initiating_change_meta)
      end
    end

    context 'when public API with include stats' do
      # Covers changes_controller.rb show line 89 (@response_data.present?) and
      # api_controller_methods.rb build_show_response line 237 (sideload_options.include?('stats')).
      it 'returns change in response for public API with include stats' do
        stub_public_api
        chg = create_change(change_params)
        allow(controller).to receive(:load_object) { controller.instance_variable_set(:@item, chg) }
        get :show, controller_params({ id: chg.display_id, type: 'CHANGE', include: 'stats' })
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        response_hash = JSON.parse(response.body)
        expect(response_hash).to have_key('change')
      ensure
        chg.destroy if chg
        stub_public_api
      end
    end
  end
end
