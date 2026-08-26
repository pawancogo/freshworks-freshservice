# frozen_string_literal: true
require 'spec_helper'
require_relative '../helpers/webhooks_spec_helper'

RSpec.describe Itil::Problem, type: :helper do
  include ItilWebhook::WebhooksSpecHelper
  include Itil::ProblemHelper
  include Itil::ApiPlanningFieldsHelper

  before do
    @test_agent = add_test_esm_agent(Account.current, get_ws_info)
    @test_agent.make_current
    ItilWebhook::Webhook.destroy_all
    create_test_webhook(:problem_create)
    create_test_webhook(:problem_update)
  end

  describe 'Problem webhook' do

    it 'should trigger create event' do
      allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
        and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
      problem = create_problem
      perform_bulk_params = {
        cls_name: problem.class.name,
        id: problem.id,
        payload_type: 'problem_create',
        event_full_type: 'problem_create'
      }
      webhook_pusher = ItilWebhook::PushToCentral.new
      webhook_pusher.perform_bulk(perform_bulk_params)
      refute_nil webhook_pusher.instance_variable_get('@payload')
    end
  end

  describe 'Problem analysis fields for webhook' do
    before do
      Workspace.current.clear_webhooks_from_cache
      @problem_for_analysis = create_problem
    end

    %w(created updated deleted).each do |operation|
      it "should trigger update event when operation is #{operation}" do
        allow_any_instance_of(Itil::ProblemCause).to(receive(:current_operation).and_return(operation))
        allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
          and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
        expect(@problem_for_analysis).to receive(:push_to_central_for_whaas_external).with(hash_including(analysis_fields: anything))
        build_planning_field(@problem_for_analysis, 'problem_cause')
      end
    end
  end
end
