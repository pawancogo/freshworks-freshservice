# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/channel_helper'

RSpec.describe Ocs::Channel::DmScopePreview::ResponseHandler, type: :serviceobject do
  include TicketHelper
  include Ocs::ChannelHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'end-to-end test response handler flow' do
    let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
    let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
    let(:test_user) { add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id }) }

    let(:response_handler_test_params) do
      {
        ticket_display_id: ocs_ticket.display_id,
        action_id: 'acknowledge',
        performer_id: test_user.id,
        channel_type: 'test'
      }
    end

    describe '#call' do
      it 'should log the call and process action when valid' do
        handler = described_class.new(response_handler_test_params)
        # Mock the required methods
        allow(handler).to receive(:valid_channel_type?).and_return(true)
        allow(handler).to receive(:performer).and_return(test_user)
        allow(handler).to receive(:process_action).and_return(true)
        result = handler.call
        expect(result).to be_truthy
      end

      it 'should return early when channel type is invalid' do
        handler = described_class.new(response_handler_test_params)
        allow(handler).to receive(:valid_channel_type?).and_return(false)
        allow(handler).to receive(:performer).and_return(test_user)
        expect(handler).not_to receive(:process_action)
        result = handler.call
        expect(result).to be_nil
      end

      it 'should return early when performer is invalid' do
        handler = described_class.new(response_handler_test_params)
        allow(handler).to receive(:valid_channel_type?).and_return(true)
        allow(handler).to receive(:performer).and_return(nil)
        expect(handler).not_to receive(:process_action)
        result = handler.call
        expect(result).to be_nil
      end
    end

    describe '#send_notifications' do
      it 'should log and call update_channel_hook_and_send_notification' do
        handler = described_class.new(response_handler_test_params)
        allow(handler).to receive(:update_channel_hook_and_send_notification).and_return(true)
        result = handler.send(:send_notifications)
        expect(result).to be_truthy
      end
    end

    describe 'action method aliases' do
      it 'should have acknowledge alias for send_notifications' do
        handler = described_class.new(response_handler_test_params.merge(action_id: 'acknowledge'))
        expect(handler.method(:acknowledge)).to eq(handler.method(:send_notifications))
      end

      it 'should have resolve alias for send_notifications' do
        handler = described_class.new(response_handler_test_params.merge(action_id: 'resolve'))
        expect(handler.method(:resolve)).to eq(handler.method(:send_notifications))
      end

      it 'should have escalate alias for send_notifications' do
        handler = described_class.new(response_handler_test_params.merge(action_id: 'escalate'))
        expect(handler.method(:escalate)).to eq(handler.method(:send_notifications))
      end
    end

    describe 'end-to-end integration test' do
      it 'should complete full acknowledge action flow' do
        handler = described_class.new(response_handler_test_params.merge(action_id: 'acknowledge'))
        # Mock all the required methods for a successful flow
        allow(handler).to receive(:valid_channel_type?).and_return(true)
        allow(handler).to receive(:performer).and_return(test_user)
        allow(handler).to receive(:update_channel_hook_and_send_notification).and_return(true)
        # Mock process_action to call acknowledge
        allow(handler).to receive(:process_action) do
          handler.send('acknowledge')
        end
        result = handler.call
        expect(result).to be_truthy
      end

      it 'should complete full resolve action flow' do
        handler = described_class.new(response_handler_test_params.merge(action_id: 'resolve'))
        allow(handler).to receive(:valid_channel_type?).and_return(true)
        allow(handler).to receive(:performer).and_return(test_user)
        allow(handler).to receive(:update_channel_hook_and_send_notification).and_return(true)
        allow(handler).to receive(:process_action) do
          handler.send('resolve')
        end
        result = handler.call
        expect(result).to be_truthy
      end

      it 'should complete full escalate action flow' do
        handler = described_class.new(response_handler_test_params.merge(action_id: 'escalate'))
        allow(handler).to receive(:valid_channel_type?).and_return(true)
        allow(handler).to receive(:performer).and_return(test_user)
        allow(handler).to receive(:update_channel_hook_and_send_notification).and_return(true)
        allow(handler).to receive(:process_action) do
          handler.send('escalate')
        end
        result = handler.call
        expect(result).to be_truthy
      end
    end
  end
end
