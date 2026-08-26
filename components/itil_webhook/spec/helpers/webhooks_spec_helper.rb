# frozen_string_literal: true

require_relative '../factories/webhooks'

module ItilWebhook
  module WebhooksSpecHelper
    def get_ws_info
      {
        workspace_info: [
          { workspace_id: Workspace.current.display_id,
            observer_of: [],
            member_of: [],
            roles: [{ role_id: Role.first.id }] }
        ]
      }
    end

    def create_test_webhook(event_type = :ticket_create, payload_subtype = nil)
      # create webhook db object with fake subscription url, webhook id, and dispatcher id and secret
      event_type_enum = ItilWebhook::Constants::PAYLOAD_TYPES[event_type]
      event_sub_type_enum = payload_subtype ? ItilWebhook::Constants::PAYLOAD_SUBTYPES[payload_subtype] : payload_subtype
      webhook = FactoryBot.create(:webhook,
                                  subscription_url: Faker::Internet.url,
                                  webhook_id: Faker::Number.number(digits: 4),
                                  dispatcher_rule_mapping_id: Faker::Number.number(digits: 4),
                                  secret: Faker::Lorem.characters(number: 10),
                                  workspace_id: Workspace.current.id,
                                  account_id: Account.current.id,
                                  created_by: User.current.id,
                                  payload_type: event_type_enum,
                                  payload_subtype: event_sub_type_enum)
      webhook.save!
      webhook
    end

    def response_result
      b = response.body
      JSON.parse(b)
    end

    def wrap_cname(params)
      { webhook: params }
    end

    def stub_whaas_subscription_service
      allow_any_instance_of(ItilWebhook::WebhookSubscriptionService).to receive(:call).
        and_return(instance_double(RestClient::Response, body: { data: { id: 700 } }.to_json, code: 201))
    end

    def stub_whaas_subscription_service_for_error
      allow_any_instance_of(ItilWebhook::WebhookSubscriptionService).to receive(:call).
        and_return(instance_double(RestClient::Response, body: { bad: { id: 700 } }.to_json, code: 400))
    end

    def stub_proxy_service_for_dispatcher_create
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).
        and_return(instance_double(RestClient::Response, body: { data: { id: 700 } }.to_json, code: 200))
    end

    def stub_proxy_service_for_dispatcher_create_error
      allow_any_instance_of(ServiceHelpers::ServiceClient).to receive(:make_request).
        and_return(instance_double(RestClient::Response, body: { bad: { id: 700 } }.to_json, code: 400))
    end

    def test_worker_arguments(action, webhook)
      {
        action: action,
        message_uuid: Faker::Lorem.characters(number: 10),
        client_ip: Faker::Internet.ip_v4_address,
        account_id: Account.current.id,
        workspace_id: Workspace.current.display_id,
        item_id: webhook.id,
      }
    end

    def dispatcher_args_from(worker_args, webhook)
      {
        action: worker_args[:action],
        webhook: webhook,
        client_ip: worker_args[:client_ip],
        message_uuid: worker_args[:message_uuid]
      }
    end
  end
end
