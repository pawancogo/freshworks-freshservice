# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Notifications::Dm::NotificationsHelper, type: :unit do
  include TicketHelper

  let(:helper_host) do
    Class.new do
      include ServiceBot::Gchat::Notifications::Dm::NotificationsHelper
      attr_accessor :ticket
    end
  end

  let(:requester) { add_new_user(@account, { active: true }) }
  let(:ticket) { create_ticket(requester_id: requester.id) }
  let(:helper) { h = helper_host.new; h.ticket = ticket; h }

  before do
    @account.main_portal_from_cache.make_current
  end

  describe '#dm_thread_support?' do
    it 'is true when VA summarize is enabled' do
      allow(Account.current).to receive_messages(va_summarize_enabled?: true)
      expect(helper.dm_thread_support?).to eq(true)
    end

    it 'is false when VA summarize is disabled' do
      allow(Account.current).to receive_messages(va_summarize_enabled?: false)
      expect(helper.dm_thread_support?).to eq(false)
    end
  end

  describe '#dm_thread_id' do
    it 'returns thread_id for gchat dm_scope thread' do
      ServicebotThread.create!(
        user_id: requester.id,
        threadable: ticket,
        channel: 'gchat',
        thread_id: 'thread-xyz',
        scope: 'dm_scope'
      )
      expect(helper.dm_thread_id[:dm_thread_id]).to eq('thread-xyz')
    end
  end

  describe '#ticket_reference_id' do
    it 'sets reference_id when no dm thread' do
      allow(ServiceBot).to receive(:thread_unique_ref_id).with(ticket.requester_id, ticket.display_id, 'ticket', 'dm').and_return('ref-123')
      expect(helper.ticket_reference_id[:reference_id]).to eq('ref-123')
    end

    it 'does not set reference_id when dm thread exists' do
      ServicebotThread.create!(
        user_id: requester.id,
        threadable: ticket,
        channel: 'gchat',
        thread_id: 'thread-xyz',
        scope: 'dm_scope'
      )
      expect(helper.ticket_reference_id[:reference_id]).to be_nil
    end
  end

  describe '#user_handle' do
    it 'returns localized system label for system user' do
      sys = Account.current.system_user_from_cache
      expect(helper.user_handle(sys)).to eq(I18n.t('answer_bot.templates.system'))
    end

    it 'returns @localpart for normal users' do
      expect(helper.user_handle(requester)).to eq("@#{requester.email.split('@').first}")
    end
  end

  describe '#dm_thread_id' do
    it 'returns nil when no matching thread exists' do
      expect(helper.dm_thread_id[:dm_thread_id]).to be_nil
    end
  end

  describe '#gchat_thread' do
    it 'returns the servicebot thread for gchat dm_scope' do
      thread = ServicebotThread.create!(
        user_id: requester.id,
        threadable: ticket,
        channel: 'gchat',
        thread_id: 'gchat-thread-abc',
        scope: 'dm_scope'
      )
      expect(helper.gchat_thread).to eq(thread)
    end

    it 'returns nil when no matching thread exists' do
      expect(helper.gchat_thread).to be_nil
    end

    it 'does not return a group_scope thread' do
      ServicebotThread.create!(
        user_id: requester.id,
        threadable: ticket,
        channel: 'gchat',
        thread_id: 'group-thread',
        scope: 'group_scope'
      )
      expect(helper.gchat_thread).to be_nil
    end

    it 'is memoized across calls' do
      ServicebotThread.create!(
        user_id: requester.id,
        threadable: ticket,
        channel: 'gchat',
        thread_id: 'gchat-thread-memo',
        scope: 'dm_scope'
      )
      first_call = helper.gchat_thread
      second_call = helper.gchat_thread
      expect(first_call).to equal(second_call)
    end
  end
end
