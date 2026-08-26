# frozen_string_literal: true
require 'spec_helper'
require_relative '../helpers/webhooks_spec_helper'

RSpec.describe Itil::Change, type: :helper do
  include ItilWebhook::WebhooksSpecHelper
  include Itil::ChangeHelper
  include Itil::ApiPlanningFieldsHelper

  before do
    @test_agent = add_test_esm_agent(Account.current, get_ws_info)
    @test_agent.make_current
    ItilWebhook::Webhook.destroy_all
    create_test_webhook(:change_create)
    create_test_webhook(:change_update)
  end

  describe 'Change webhook' do

    it 'should trigger create event' do
      allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
        and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
      change = create_change
      perform_bulk_params = {
        cls_name: change.class.name,
        id: change.id,
        payload_type: 'change_create',
        event_full_type: 'change_create'
      }
      webhook_pusher = ItilWebhook::PushToCentral.new
      webhook_pusher.perform_bulk(perform_bulk_params)
      refute_nil webhook_pusher.instance_variable_get('@payload')
    end
  end

  describe 'Change planning fields for webhook' do
    before do
      Workspace.current.clear_webhooks_from_cache
      @change_for_analysis = create_change
    end

    %w(created updated deleted).each do |operation|
      it "should trigger update event when operation is #{operation}" do
        allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
          and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
        allow_any_instance_of(Itil::ChangeReason).to(receive(:current_operation).and_return(operation))
        expect(@change_for_analysis).to receive(:push_to_central_for_whaas_external).with(hash_including(planning_fields: anything))
        build_planning_field(@change_for_analysis, 'change_reason')
      end
    end

    it 'should not trigger update event when review note is touched' do
      allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
        and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
      expect(@change_for_analysis).not_to receive(:push_to_central_for_whaas_external).with(hash_including(planning_fields: anything))
      build_planning_field(@change_for_analysis, 'change_review')
    end

    it 'should trigger update event for custom field as well' do
      allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
        and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
      expect(@change_for_analysis).to receive(:push_to_central_for_whaas_external).with(hash_including(planning_fields: anything))
      cpf = custom_planning_field
      build_planning_field(@change_for_analysis, nil, cpf)
    end
  end
end
