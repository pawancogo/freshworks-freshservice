# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/ocs/channel_helper'

RSpec.describe Ocs::Channel::DmScopePreview::NotifyPreviewUser, type: :serviceobject do
  include TicketHelper
  include Ocs::ChannelHelper
  include GroupHelper

  before_all do
    @account.features.oncall_scheduling.create
  end

  describe 'end-to-end test notification flow' do
    let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }
    let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }
    let(:test_user) { add_test_agent(@account, { role: @account.roles.find_by(name: 'Admin')&.id }) }

    let(:ticket_created_test_params) do
      {
        ticket_display_id: ocs_ticket.display_id,
        notify_to: [{ user_id: test_user.id, notification_log_id: SecureRandom.hex, type: :agent }],
        template: 'ticket_created_notification',
        channel_type: 'test'
      }
    end

    let(:ticket_updated_test_params) do
      {
        ticket_display_id: ocs_ticket.display_id,
        notify_to: [test_user.id],
        action_id: 'acknowledge',
        performer_id: @agent.id,
        template: 'ticket_updated_notification',
        channel_type: 'test'
      }
    end

    describe '#ticket_created_call' do
      it 'should create ticket notification message for test user' do
        notify_test_user = described_class.new(ticket_created_test_params)
        user_obj = test_user
        notifier = { user_id: test_user.id, notification_log_id: SecureRandom.hex, type: :agent }
        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketCreated).to receive(:call).once.and_return(true)
        result = notify_test_user.ticket_created_call(user_obj, notifier)
        expect(result).to be_truthy
      end

      it 'should build ticket created payload with user name' do
        notify_test_user = described_class.new(ticket_created_test_params)
        user_obj = test_user
        notifier = { user_id: test_user.id, notification_log_id: SecureRandom.hex, type: :agent }
        payload = notify_test_user.send(:ticket_created_payload, user_obj, notifier)
        expect(payload[:user_name]).to eq(user_obj.name)
        expect(payload[:ticket_display_id]).to eq(ocs_ticket.display_id)
        expect(payload[:user_email]).to eq(user_obj.email)
        expect(payload[:ocs_user_type].to_s).to eq('agent')
      end
    end

    describe '#message_ticket_update' do
      it 'should create ticket update message for test user' do
        notify_test_user = described_class.new(ticket_updated_test_params)
        user_obj = test_user
        expect_any_instance_of(Ocs::Channel::DmScopePreview::Message::TicketUpdated).to receive(:call).once.and_return(true)
        result = notify_test_user.message_ticket_update(user_obj)
        expect(result).to be_truthy
      end

      it 'should build ticket update payload with user name' do
        notify_test_user = described_class.new(ticket_updated_test_params)
        user_obj = test_user
        user_obj.make_current
        payload = notify_test_user.send(:ticket_update_payload, user_obj)
        expect(payload[:user_name]).to eq(user_obj.name)
        expect(payload[:ticket_display_id]).to eq(ocs_ticket.display_id)
        expect(payload[:action_id]).to eq('acknowledge')
        expect(payload[:performer_id]).to eq(@agent.id)
      ensure
        User.reset_current_user
      end
    end

    describe '#ticket_updated_notification' do
      it 'should call notify_users_on_ticket_update' do
        notify_test_user = described_class.new(ticket_updated_test_params)
        expect(notify_test_user).to receive(:notify_users_on_ticket_update).once.and_return(true)
        result = notify_test_user.ticket_updated_notification
        expect(result).to be_truthy
      end
    end

    describe 'template aliases' do
      it 'should have correct method aliases' do
        notify_test_user = described_class.new(ticket_created_test_params)
        expect(notify_test_user.method(:ticket_created_notification_msteams)).to eq(notify_test_user.method(:notify_users_on_ticket_create))
        expect(notify_test_user.method(:ticket_created_notification)).to eq(notify_test_user.method(:notify_users_on_ticket_create))
        expect(notify_test_user.method(:ticket_updated_notification_msteams)).to eq(notify_test_user.method(:ticket_updated_notification))
      end
    end

    describe '#get_user_select_params' do
      it 'should return correct user select parameters' do
        notify_test_user = described_class.new(ticket_created_test_params)
        expected_params = [:id, :name, :helpdesk_agent, :email]
        expect(notify_test_user.send(:get_user_select_params)).to match_array(expected_params)
      end
    end
  end
end
