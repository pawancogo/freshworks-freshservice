# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Itil::Integrations::PagerdutyUpdates do
  include Itil::Integrations::PagerdutyUpdates
  include IntegrationsHelper
  include TicketHelper
  include UsersHelper

  before do
    @app_name = 'pagerduty'
    @input_options = { inputs: { pd_domain: "dev-freshservicedev", default_service: "PZ2Z3AF", webhook_v2: 'true', api_key: 'dummytoken', auth_key: 'dummytoken' } }
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_create).and_return(:true)
    allow_any_instance_of(Integrations::InstalledApplication).to receive(:marketplace_app_update).and_return(:true)
    @application = FactoryBot.build(:application, name: "pagerduty",
                            display_name: "pagerduty",
                            listing_order: 28,
                            options: {},
                            application_type: "pagerduty")
    @application.save(validate: false)
    @installed_application = FactoryBot.build(:installed_application, "application_id" => @application.id, "account_id" => @account.id, "configs" => @input_options)
    @installed_application.save
    user_config = {account: 'dev-freshservicedev', service_key: 'c42e91daad204608c041fabc8c6cf68b', service_name: 'ghost'}
    @user_creds = Integrations::UserCredential.add_or_update(@installed_application, Account.current.agents.first, user_config)
  end
  describe 'should trigger an' do
    it 'event to pagerduty when integrated resources is present' do
      ticket_obj = create_ticket
      params = {act_on: ticket_obj}
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({text: '{"id": 101, "status":"success", "code": 201, "dedup_key": "testdedupkey"}', status: 'success', content_type: 'application/json', status: 200})
      trigger_event_to_pagerduty(params)
      expect(get_others_redis_key(Redis::RedisKeys.multi_key(:pagerduty_sync, ticket_obj.account.id, 'testdedupkey'))).not_to be_nil
    end
    it 'updates to pagerduty when ticket status is changed' do
      ticket = create_ticket( status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'))
      expect_any_instance_of(Itil::Integrations::PagerdutyUpdates).to receive(:get_mapped_integrated_resource).and_return({'remote_id' => 'KJDFKJFDK'})
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({dedup_key: 'testdedupkey', text: 'test', status: 'success', content_type: 'application/json', status: 200})
      params = {act_on: ticket, args: {current_user_id: Account.current.agents.first.id, act_on_class: 'Helpdesk::Ticket', act_on: 'status'}}
      trigger_updates_to_pagerduty(params)
      expect(get_others_redis_key(Redis::RedisKeys.multi_key(:pagerduty_resolved, Account.current.id, ticket.id))).to be_nil
    end
    it 'updates to pagerduty when a ticket is deleted' do
      ticket = create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'), spam: true)
      expect_any_instance_of(Itil::Integrations::PagerdutyUpdates).to receive(:get_mapped_integrated_resource).and_return({'remote_id' => 'KJDFKJFDK'})
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({text: '{"users": [{"id":"testid"}]}', status: 'success', content_type: 'application/json', status: 201})
      params = {act_on: ticket, args: {current_user_id: Account.current.agents.first.id, act_on_class: 'Helpdesk::Ticket', act_on: 'spam'}}
      trigger_updates_to_pagerduty(params)
      expect(get_others_redis_key(Redis::RedisKeys.multi_key(:pagerduty_resolved, Account.current.id, ticket.id))).to be_nil
    end
  end

  describe 'should not trigger an' do
    it 'events when integrated resources is not present' do
      ticket_obj = create_ticket
      params = {act_on: ticket_obj}
      expect_any_instance_of(Itil::Integrations::PagerdutyUpdates).to receive(:get_mapped_integrated_resource).and_return("KJT345KJ")
      trigger_event_to_pagerduty(params)
      expect(get_others_redis_key(Redis::RedisKeys.multi_key(:pagerduty_sync, ticket_obj.account.id, 'testdedupkey'))).to be_nil
    end
    it 'updates to pagerduty when integration resource is not present' do
      ticket = create_ticket(status: ::Ticket::TicketField::TicketStatus::DEFAULT_STATUSES.key('Resolved'))
      allow_any_instance_of(HttpRequestProxy).to receive(:fetch).and_return({dedup_key: 'testdedupkey', text: 'test', status: 'success', content_type: 'application/json', status: 200})
      params = {act_on: ticket, args: {current_user_id: Account.current.agents.first.id, act_on_class: 'Helpdesk::Ticket', act_on: 'status'}}
      trigger_updates_to_pagerduty(params)
      expect(get_others_redis_key(Redis::RedisKeys.multi_key(:pagerduty_resolved, Account.current.id, ticket.id))).to be_nil
    end
  end
end
