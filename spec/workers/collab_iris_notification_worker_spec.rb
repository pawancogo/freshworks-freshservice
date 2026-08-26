# frozen_string_literal: true

require 'spec_helper'
RSpec.describe CollabIrisNotificationWorker do
  include UsersHelper
  include Ticket::TicketsTestHelper
  let(:worker) { described_class.new }
  describe '#perform' do

    it 'should not throw exception when collab_added_to is sent in params' do
      agent = add_test_agent
      Sidekiq::Worker.clear_all
      payload = {metadata: {collab_added_to: {}, sid: nil}, current_user_id: agent.id, sid: nil, ticket_display_id: create_ticket.display_id}
      expect { worker.perform(payload) }.to_not(raise_error)
    end

    it 'should push to central when key is hk_notify' do
      agent = add_test_agent
      Sidekiq::Worker.clear_all
      allow(worker).to receive(:push_to_central).and_call_original
      payload = {metadata: {hk_notify: [{invite: true, user_id: agent.id, notify_owner: agent.id}], sid: nil}, current_user_id: agent.id, sid: nil, ticket_display_id: create_ticket.display_id}
      worker.perform(payload)
      expect(worker).to have_received(:push_to_central)
    end

    it 'should include freshid_account_id in iris_payload' do
      agent = add_test_agent
      ticket = create_ticket
      noti_info = { mid: 'test_mid', updated_at: Time.now.utc, metadata: { sid: nil } }
      worker.instance_variable_set(:@current_account, @account)
      worker.instance_variable_set(:@current_user, agent)
      worker.instance_variable_set(:@ticket, ticket)
      worker.instance_variable_set(:@noti_info, noti_info)
      payload = worker.send(:iris_payload, :members)
      expect(payload[:freshid_account_id]).to eq(@account.freshid_account_id.to_s)
      expect(payload[:account_id]).to eq(@account.id.to_s)
    end
  end
end
