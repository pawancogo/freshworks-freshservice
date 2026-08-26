# frozen_string_literal: true
require 'spec_helper'
require 'sidekiq/testing'
require Rails.root.join('components/csat/spec/helpers/csat/survey_serv_helper')

module Admin
  RSpec.describe WorkspacesController, type: :controller, v2_controller: true do
    include ::GroupHelper
    include ::ControllerTestHelper
    include ::SlaPoliciesTestHelper
    include ::BusinessCalendarsHelper
    include ::SurveysTestHelper
    include ::BusinessRulesHelper
    include ::AutomationsHelper
    include ::WorkflowsHelper
    include AgentHelper
    include RolesHelper
    include WorkspaceHelper
    include WorkspacesHelper
    include AccountHelper
    include ::Csat::SurveyServHelper
    include Cmdb::CmdbTestHelper
    include ClientHelper

    before do
      setup
      login_as(@agent)
    end

    before_all do
      delete_all_business_calendar_except_default
      @account = @account.make_current
      @agent.make_current
      workspace_form_setup
    end

    def workspace_form_setup
      @account.workspace_form.destroy if @account.workspace_form
      @workspace_form = @account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
      @workspace_form.save!
    end

    describe 'GET #agents and channel_api? (agent_id in payload)' do
      it 'includes agent_id in each agent when channel_api? is true' do
        stub_private_api
        allow(controller).to receive(:channel_api?).and_return(true)
        test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : build_workspace_for_agents_spec(false)
        get :agents, params: construct_params({ id: test_workspace.display_id })[:params]
        expect(response).to have_http_status(:ok)
        result = JSON.parse(response.body)
        expect(result['agents']).not_to be_empty
        result['agents'].each do |agent_hash|
          expect(agent_hash).to have_key('agent_id')
          expect(agent_hash['agent_id']).to be_present
        end
      ensure
        stub_public_api
      end

      it 'does not include agent_id in agents when channel_api? is false' do
        stub_private_api
        allow(controller).to receive(:channel_api?).and_return(false)
        test_workspace = Account.current.workspaces.present? ? Account.current.workspaces.primary_workspace : build_workspace_for_agents_spec(false)
        get :agents, params: construct_params({ id: test_workspace.display_id })[:params]
        expect(response).to have_http_status(:ok)
        result = JSON.parse(response.body)
        expect(result['agents']).not_to be_empty
        result['agents'].each do |agent_hash|
          expect(agent_hash).not_to have_key('agent_id')
        end
      ensure
        stub_public_api
      end

      def build_workspace_for_agents_spec(primary = false, name = Faker::Name.name, template_type = Workspace::TEMPLATE_TYPE[:hr], display_id = FactoryBot.generate(:workspace_helper_display_id), status = 1)
        Account.current.workspaces.create(
          { name: name,
            state: status,
            template_type: template_type,
            display_id: display_id,
            primary: primary }
        )
      end
    end
  end
end
