# frozen_string_literal: true

require 'spec_helper'
require_relative '../../support/routes_helper'

describe Admin::WorkflowsController, type: :controller do
  setup :activate_authlogic
  include RoutesHelper
  include TicketHelper
  include WorkflowsHelper
  include WorkspaceHelper
  include SendEmailTransformerHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Itil::BoLegoHelper
  include ItamSpecHelper

  before(:each) do
    login_admin
  end

  before_all do
    @account.features.workflow.create
  end

  describe '#wf_params_hash' do
    let(:controller) { Admin::WorkflowsController.new }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(Workspace).to receive(:current).and_return(@account.workspaces.first)
      allow(Workspace).to receive(:primary_workspace).and_return(@account.workspaces.first)
      allow(@account).to receive(:er_system_events?).and_return(true)
      allow(CustomTranslate).to receive(:by_strategy).and_return('translated')
      allow(controller).to receive(:request).and_return(double(host: 'example.com'))
      allow(controller).to receive(:all_agents_records).and_return([])

      # stub heavy helpers invoked by wf_params_hash
      allow(controller).to receive(:wf_placeholders).and_return(:placeholders)
      allow(controller).to receive(:target_actions).and_return(:target_actions)
      allow(controller).to receive(:associate_placeholders).and_return(:associate_placeholders)
      allow(controller).to receive(:events_list).and_return(:events)
      allow(controller).to receive(:actions_list).and_return(:actions)
      allow(controller).to receive(:filter_list).and_return(:filters)
      allow(controller).to receive(:wf_associated_actions).and_return(:assoc_actions)
      allow(controller).to receive(:tickets_actions).and_return(:ticket_actions)
      allow(controller).to receive(:fetch_config).and_return(:entity_meta)
      allow(controller).to receive(:common_params_hsh).and_return({})
      allow(controller).to receive(:workflow_apps_feature).and_return(false)
      allow(controller).to receive(:reader_choices).and_return([])
      allow(controller).to receive(:reader_list).and_return([])
      allow(controller).to receive(:subflow_choices).and_return([])
      allow(controller).to receive(:loop_block_def).and_return({})
      allow(controller).to receive(:fetch_expression_operations).and_return({})
      allow(controller).to receive(:bh_choices).and_return([])
      allow(controller).to receive(:time_zone_choices).and_return([])
      allow(controller).to receive(:days_attr_choices).and_return([])
      allow(controller).to receive(:months_attr_choices).and_return([])
      allow(TimeZone).to receive(:find_time_zone).and_return('UTC')
      allow(controller).to receive(:reader_fields_data).and_return({})
    end

    {
      ticket: [:email_delivery_failed, :fr_response_sla_violated, :sla_violated],
      problem: [:sla_violated],
      change: [:sla_violated],
      release: [],
      task: [:ola_violated],
      asset: [],
      application_user: []
    }.each do |module_type, expected_events|
      it "merges system events for #{module_type}" do
        allow(controller).to receive(:module_type).and_return(module_type)
        result = controller.send(:wf_params_hash)

        expect(result[:system_events].map { |h| h[:name] }).to eq(expected_events)
      end
    end

    context '#system_events_list' do
      it 'returns system events list for module type' do
        allow(controller).to receive(:module_type).and_return(:task)
        allow(controller).to receive(:task_system_events_def).and_return([{
                                                                            name: :ola_violated,
                                                                            domtype: :label,
                                                                            choices: nil,
                                                                            type: 0
                                                                          }])
        allow(CustomTranslate).to receive(:by_strategy).and_return('OLA Violated')

        result = controller.send(:system_events_list)

        expect(result).to be_an(Array)
        expect(result.first[:name]).to eq(:ola_violated)
      end

      it 'skips blank events' do
        allow(controller).to receive(:module_type).and_return(:task)
        allow(controller).to receive(:task_system_events_def).and_return([{
                                                                            name: :ola_violated,
                                                                            domtype: :label,
                                                                            choices: nil,
                                                                            type: 0
                                                                          }, nil, []])

        result = controller.send(:system_events_list)

        expect(result.length).to eq(1)
        expect(result.first[:name]).to eq(:ola_violated)
      end

      it 'returns an empty list for application_user via application_user_system_events_def' do
        allow(controller).to receive(:module_type).and_return(:application_user)

        result = controller.send(:system_events_list)

        expect(result).to eq([])
      end
    end
  end
end

RSpec.describe Admin::TicketWorkflowsController, type: :controller do
  setup :activate_authlogic
  include WorkflowsHelper
  include WorkspaceHelper

  before(:each) do
    login_admin
    @account.make_current
    ActsAsTenant.current_tenant = @account
  end

  before_all do
    @account.features.workflow.create
  end

  after do
    ActsAsTenant.current_tenant = nil
  end

  describe 'GET #show JSON — load_workflow_filters (ER subflows integration)' do
    let(:workflow) { create_workflow({ account_id: @account.id, module_id: 1 }) }

    # Full load_filters runs wf_params_hash → actions_list → task form → S3; stub heavy steps so we only assert skip vs load_orchestration_apps.
    before do
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:wf_params_hash).and_return({})
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:mod_specific_nodes).and_return([])
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:common_params_hsh).and_return({})
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:get_max_keys).and_return({})
      empty_subflow_rows = double(map: [])
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:fetch_global_subflows).and_return(
        double(select: empty_subflow_rows)
      )
      allow_any_instance_of(Admin::TicketWorkflowsController).to receive(:fetch_workspace_subflows).and_return(
        double(select: empty_subflow_rows)
      )
    end

    context 'when ER workflow execution job id and ER subflows are enabled' do
      before do
        Account.current.enable_er_wf_execution_job_id!
        Account.current.enable_er_subflows!
      end

      after do
        Account.current.clear_er_wf_execution_job_id!
        Account.current.clear_er_subflows!
      end

      it 'skips load_orchestration_apps when load_workflow_filters is false (grid-only JSON clients)' do
        expect_any_instance_of(Admin::TicketWorkflowsController).not_to receive(:load_orchestration_apps)

        get :show, format: :json, params: { id: workflow.id, module_type: 'ticket', load_workflow_filters: false }

        expect(response).to have_http_status(:ok)
      end

      it 'runs full load_filters path when load_workflow_filters is true' do
        expect_any_instance_of(Admin::TicketWorkflowsController).to receive(:load_orchestration_apps).at_least(:once).and_return({ installed_apps: [] })

        get :show, format: :json, params: { id: workflow.id, module_type: 'ticket', load_workflow_filters: true }

        expect(response).to have_http_status(:ok)
      end

      it 'runs full load_filters path when load_workflow_filters is omitted' do
        expect_any_instance_of(Admin::TicketWorkflowsController).to receive(:load_orchestration_apps).at_least(:once).and_return({ installed_apps: [] })

        get :show, format: :json, params: { id: workflow.id, module_type: 'ticket' }

        expect(response).to have_http_status(:ok)
      end

      it 'treats string "false" like boolean false for load_workflow_filters' do
        expect_any_instance_of(Admin::TicketWorkflowsController).not_to receive(:load_orchestration_apps)

        get :show, format: :json, params: { id: workflow.id, module_type: 'ticket', load_workflow_filters: 'false' }

        expect(response).to have_http_status(:ok)
      end
    end

    context 'when ER subflows are not enabled' do
      before do
        Account.current.clear_er_wf_execution_job_id!
        Account.current.clear_er_subflows!
      end

      it 'ignores load_workflow_filters=false and still runs load_orchestration_apps' do
        expect_any_instance_of(Admin::TicketWorkflowsController).to receive(:load_orchestration_apps).at_least(:once).and_return({ installed_apps: [] })

        get :show, format: :json, params: { id: workflow.id, module_type: 'ticket', load_workflow_filters: false }

        expect(response).to have_http_status(:ok)
      end
    end
  end
end
