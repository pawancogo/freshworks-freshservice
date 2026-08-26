# frozen_string_literal: true
# spec/models/servicebot_thread_spec.rb

require 'rails_helper'

RSpec.describe ServicebotThread, type: :model do
  include TicketHelper
  describe 'associations' do
    it { should belong_to(:account) }
    it { should belong_to(:user) }
    it { should belong_to(:threadable) }
  end

  describe 'validations' do
    it { should validate_presence_of(:user_id) }
    it { should validate_presence_of(:threadable_type) }
    it { should validate_presence_of(:channel) }
    it { should validate_presence_of(:thread_id) }
    it { should validate_presence_of(:threadable_id) }
    it { should define_enum_for(:channel).with_values(slack: 1, msteams: 2, gchat: 3) }
  end

  describe 'polymorphic associations' do
    it 'associates with a ticket' do
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      servicebot_thread = ServicebotThread.create(threadable: ticket)
      expect(servicebot_thread.threadable).to eq(ticket)
    end
  end

  describe 'persistence' do
    it 'validates if the object is persisted to the database' do
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      servicebot_thread = ServicebotThread.create(user: @agent, threadable: ticket, thread_id: '1234', channel: :slack, scope: 'dm_scope')
      expect(servicebot_thread.persisted?).to be true
    end

    it 'persists a gchat channel thread' do
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      servicebot_thread = ServicebotThread.create(user: @agent, threadable: ticket, thread_id: 'spaces/AAA/threads/t1', channel: :gchat, scope: 'dm_scope')
      expect(servicebot_thread.persisted?).to be true
      expect(servicebot_thread.gchat?).to be true
    end
  end
end
