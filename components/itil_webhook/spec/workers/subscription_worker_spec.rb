# frozen_string_literal: true
require 'spec_helper'
require_relative '../helpers/webhooks_spec_helper'

RSpec.describe ItilWebhook::SubscriptionWorker, type: :helper do
  include ItilWebhook::WebhooksSpecHelper

  let(:worker) { described_class.new }

  before do
    allow_any_instance_of(Account).to(receive(:has_features?)).with([:itil_modules, :devops_platform]).and_return(true)
    @test_agent = add_test_esm_agent(Account.current, get_ws_info)
    @test_agent.make_current
    ItilWebhook::Webhook.destroy_all
    @webhook_temp = create_test_webhook(:ticket_create)
  end

  describe 'SubscriptionWorker' do
    describe 'positive test cases' do
      it 'should trigger dispatcher service for create' do
        @webhook_temp.dispatcher_rule_mapping_id = nil
        @webhook_temp.save
        worker_args = test_worker_arguments(:create, @webhook_temp)
        allow(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: { data: { id: 700 } }.to_json, code: 201))
        expect(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        worker.perform(worker_args)
      end

      it 'should trigger dispatcher service for delete' do
        worker_args = test_worker_arguments(:destroy, @webhook_temp)
        allow(ItilWebhook::WebhookSubscriptionService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 200))
        allow(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 200))

        expect(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        worker.perform(worker_args)
      end
    end

    describe 'negative test cases' do
      it 'should not trigger dispatcher service for create when dispatcher mapping is already present' do
        worker_args = test_worker_arguments(:create, @webhook_temp)
        allow(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: { data: { id: 700 } }.to_json, code: 201))
        expect(ItilWebhook::WebhookDispatcherRuleService).not_to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        worker.perform(worker_args)
      end

      it 'should not trigger dispatcher service for delete instead should call subscription deleted' do
        @webhook_temp.dispatcher_rule_mapping_id = nil
        @webhook_temp.save
        worker_args = test_worker_arguments(:destroy, @webhook_temp)
        allow(ItilWebhook::WebhookSubscriptionService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 200))
        allow(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 200))

        expect(ItilWebhook::WebhookDispatcherRuleService).not_to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        expect(ItilWebhook::WebhookSubscriptionService).to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        worker.perform(worker_args)
      end

      it 'should not trigger dispatcher service for deleteor for subscription deleted' do
        @webhook_temp.dispatcher_rule_mapping_id = nil
        @webhook_temp.webhook_id = nil
        @webhook_temp.save
        worker_args = test_worker_arguments(:destroy, @webhook_temp)
        allow(ItilWebhook::WebhookSubscriptionService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 200))
        allow(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 200))

        expect(ItilWebhook::WebhookDispatcherRuleService).not_to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        expect(ItilWebhook::WebhookSubscriptionService).not_to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        worker.perform(worker_args)
      end

      it 'should trigger dispatcher service for create with error from platform service' do
        @webhook_temp.dispatcher_rule_mapping_id = nil
        @webhook_temp.save
        worker_args = test_worker_arguments(:create, @webhook_temp)
        allow(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: { bad: { id: 700 } }.to_json, code: 400))
        expect(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        begin
          worker.perform(worker_args)
        rescue => e
          expect(e).to be_present
        end
      end

      it 'should trigger dispatcher service for delete with error from platform service' do
        worker_args = test_worker_arguments(:destroy, @webhook_temp)
        allow(ItilWebhook::WebhookSubscriptionService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 200))
        allow(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 400))

        expect(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        begin
          worker.perform(worker_args)
        rescue => e
          expect(e).to be_present
        end
      end

      it 'should trigger subscription service for delete with error from platform service' do
        worker_args = test_worker_arguments(:destroy, @webhook_temp)
        allow(ItilWebhook::WebhookSubscriptionService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 400))
        allow(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: {}.to_json, code: 200))

        expect(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).with(
          dispatcher_args_from(worker_args, @webhook_temp))
        begin
          worker.perform(worker_args)
        rescue => e
          expect(e).to be_present
        end
      end

      it 'should trigger dispatcher service for create without workspace_id' do
        worker_args = test_worker_arguments(:create, @webhook_temp)
        worker_args.delete(:workspace_id)
        allow(ItilWebhook::WebhookDispatcherRuleService).to receive(:call).
          and_return(instance_double(RestClient::Response, body: { bad: { id: 700 } }.to_json, code: 400))
        begin
          worker.perform(worker_args)
        rescue => e
          expect(e).to be_present
        end
      end
    end
  end
end
