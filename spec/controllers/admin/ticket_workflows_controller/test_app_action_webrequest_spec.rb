# frozen_string_literal: true

require 'spec_helper'

# Webrequest branch of #test_app_action (Admin::WorkflowsController); kept out of
# ticket_workflows_controller_spec.rb to avoid adding to an already slow file.
RSpec.describe Admin::TicketWorkflowsController, type: :controller do
  include TicketHelper
  include WorkflowsHelper
  include Itil::Action
  include WorkspaceHelper
  include MarketplaceHelper

  setup :activate_authlogic

  before(:each) do
    @agent.make_current
    @account = Account.fetch_by_id(@account.id).reload.make_current
    ActsAsTenant.current_tenant = @account
    @account.clear_account_features_cache
    @account.features.workflow.create
    @account.enable_workflow_apps!
    login_admin
    allow_any_instance_of(Account).to receive(:urgency_impact_present?).and_return(true)
  end

  describe '#test_app_action webrequest preview' do
    it 'returns 400 when params body is not valid JSON after liquid resolution' do
      allow_any_instance_of(HttpRequestProxyForWf).to receive(:verify_url).and_return(true)
      invalid_msg = I18n.t('js_translations.execution_logs.invalid_json_format')
      params = {
        request_type: 1,
        url: Faker::Internet.url,
        osr_config: {},
        title: Faker::Lorem.sentence(word_count: 1),
        authentication: { auth_type: 2, auth_key: Faker::Internet.email, auth_value: Faker::Internet.password },
        headers: {},
        params: 'not-valid-json-body',
        preview_webreq_code: 'ticket_778_55001',
        node_id: 55001,
        node_label_id: 1,
        node_type: 'webrequest',
        id: 778
      }
      allow_any_instance_of(FreshRequest::Client).to receive(:post).and_return(FreshRequest::Response.new(app_status))
      post :test_app_action, params: params, format: :json
      resp_body = JSON.parse(response.body)
      expect(resp_body['success']).to be false
      expect(resp_body['status_code']).to eq(400)
      expect(resp_body['message']).to eq(invalid_msg)
    end
  end
end
