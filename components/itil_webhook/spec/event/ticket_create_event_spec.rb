# frozen_string_literal: true
require 'spec_helper'
require_relative '../helpers/webhooks_spec_helper'

RSpec.describe Helpdesk::Ticket, type: :helper do
  include ItilWebhook::WebhooksSpecHelper
  include TicketHelper

  before do
    @test_agent = add_test_esm_agent(Account.current, get_ws_info)
    @test_agent.make_current
    ItilWebhook::Webhook.destroy_all
    @webhook_temp_create = create_test_webhook(:ticket_create)
    @webhook_temp_update = create_test_webhook(:ticket_update)
    2.times { create_test_webhook(:ticket_update, :asset_associated) }
  end

  describe 'Ticket webhook' do

    it 'should trigger create event' do
      allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
        and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
      ticket = create_ticket
      perform_bulk_params = {
        cls_name: ticket.class.name,
        id: ticket.id,
        payload_type: 'ticket_create',
        event_full_type: 'ticket_create'
      }
      webhook_pusher = ItilWebhook::PushToCentral.new
      webhook_pusher.perform_bulk(perform_bulk_params)
      refute_nil webhook_pusher.instance_variable_get('@payload')
    end

    it 'should add account id in payload if account.current not set' do
      Account.reset_current_account
      data = CentralBlueprint.render_as_hash({}, { view: :whaas, account_id: 1256 })
      assert_equal data[:account_id], 1256
    end

    it 'checks caches webhooks in workspace' do
      Workspace.current.webhooks_from_cache
      refute_nil Workspace.current.instance_variable_get(:@cached_webhooks)
      Workspace.current.clear_webhooks_from_cache
      assert_nil Workspace.current.instance_variable_get(:@cached_webhooks)
    end

    context 'update context' do
      it 'should trigger update event for when description is not present' do
        allow_any_instance_of(FreshpipeServices::PushToCentral).to(receive(:make_request)).
          and_return(instance_double(RestClient::Response, body: { data: { accepted: 200 } }.to_json, code: 200))
        ticket = create_ticket
        ticket = Account.current.tickets.find_by(id: ticket.id)
        ticket.urgency = ticket.urgency + 1
        ticket.save
      end
    end
  end

  describe 'redis case and worker check' do
    it 'should trigger live trigger job when create ticket is fired but redis flag is on' do
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        create_ticket
        job = Sidekiq::Queues.jobs_by_worker['ItilWebhook::WhaasCentralWorker']
        assert_equal 1, job.size
      end
    end
  end
end
