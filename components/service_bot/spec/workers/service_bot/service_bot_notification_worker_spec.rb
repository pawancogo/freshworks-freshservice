# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ServiceBotNotificationsWorker do
  include TicketHelper

  let(:worker) { described_class.new }

  before_all do
    @requester = add_new_user(@account, {active: true})
    @account.main_portal_from_cache.make_current
  end

  describe '#perform' do
    context 'when ticket is created' do
      it 'should notify ticket_confirmation to requester' do
        ticket = create_ticket({status: 2, requester_id: @requester.id})
        worker.perform({
          config_name: 'ticket_confirmation',
          object_id: ticket.display_id,
          channel_type: :service_bot_slack,
          options: { doer_id: @requester.id }
        })
      end
    end

    context 'when user app connected' do
      it 'should notify the user' do
        worker.perform({
          config_name: :welcome_message,
          options: { notifier_id: @agent.id },
          channel_type: :service_bot_slack
        })
      end
    end

    context 'when channel is Google Chat' do
      let(:gchat_requester) { add_new_user(@account, { active: true }) }

      before do
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return(true)
      end

      it 'routes ticket_confirmation through Gchat DmHandler' do
        ticket = create_ticket({ status: 2, requester_id: gchat_requester.id })
        gchat_requester.make_current
        expect(ServiceBot::Gchat::Notifications::DmHandler).to receive(:new).with(
          hash_including(
            config_name: 'ticket_confirmation',
            object_id: ticket.id,
            options: hash_including(doer_id: gchat_requester.id)
          )
        ).and_call_original

        worker.perform({
          config_name: 'ticket_confirmation',
          object_id: ticket.id,
          channel_type: :service_bot_gchat,
          options: { doer_id: gchat_requester.id }
        })
      end

      it 'routes welcome_message through Gchat DmHandler' do
        expect(ServiceBot::Gchat::Notifications::DmHandler).to receive(:new).with(
          hash_including(
            config_name: :welcome_message,
            object_id: nil,
            options: hash_including(notifier_id: @agent.id)
          )
        ).and_call_original

        worker.perform({
          config_name: :welcome_message,
          options: { notifier_id: @agent.id },
          channel_type: :service_bot_gchat
        })
      end
    end
  end
end
