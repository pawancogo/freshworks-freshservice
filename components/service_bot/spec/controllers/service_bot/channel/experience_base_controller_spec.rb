# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Channel::ExperienceBaseController do

  def payload(option)
    { metadata: { request_tag: '585e962a-4938-4f8d-989a-cf6a07e7368f' }, app_users: [{ role: 2, user_id: 7839866231327288000, profile: { is_oauth_done: 0, bot: false, profile_id: 7839866231327287000, name: option[:user_email], is_bot: false, profile_unique_id: option[:user_email], external_user_id: 'ac589211-71be-4633-b5b8-f9cdd938d057', "timezone": option[:timezone] || 'Asia/Kolkata' }, external_user_id: '7839866231327287829' }], app_user_ids: [7839866231327288000], message: { values: {}, content: { text: '<at>ServiceBot (Freshttl)</at> hi', type: 'TEXT' } }, version: 'channel', channel_message_id: '1681910375688', ext_conversation_id: '19:5275ad16e5054c13bed2fe59d6b30150@thread.tacv2', channel_thread_id: '1681907106335', group_parent_id: 2438, group_id: 783986623132667512, received_at: 1681910376938, client: { channel_unique_id: 'abe92291-f109-4e88-9d54-2259bb87bd6c', account_id: option[:account_id], account_domain: 'acmecorp.freshttl.com', app_version: '2', org_id: 460350611790661250, owner_application_id: 3, application_id: 3, channel_id: 1094 }, event: 'MESSAGE_RECEIVED', region: 'freshttl.com', channel_type: option[:channel_type], bundle: { type: 'None' }, request_id: '585e962a-4938-4f8d-989a-cf6a07e7368f' }
  end

  describe '#set_locale' do
    context 'when channel is slack' do
      it 'sets the locale' do
        @account.make_current
        @agent.make_current
        allow(subject).to receive(:params).and_return(channel_type: 'SLACK')
        expect(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
        subject.send(:set_locale)
      end
    end

    context 'when channel is msteams' do
      it 'sets the locale' do
        @account.make_current
        @agent.make_current
        allow(subject).to receive(:params).and_return(channel_type: 'MS_TEAMS')
        expect(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
        subject.send(:set_locale)
      end
    end
  end

  describe '#valid_user?' do
    context 'when channel_user is present' do
      it 'does not respond with :accepted' do
        allow(subject).to receive(:channel_user).and_return(double('channel_user'))
        allow(subject).to receive(:params).and_return(payload({ channel_type: 'SLACK', account_id: 1 }))
        expect(subject).not_to receive(:head).with(:accepted)
        subject.send(:valid_user?)
      end
    end

    context 'when channel_user is nil' do
      it 'responds with :accepted' do
        allow(subject).to receive(:channel_user).and_return(nil)
        allow(subject).to receive(:params).and_return(payload({ channel_type: 'SLACK', account_id: 1 }))
        expect(subject).to receive(:head).with(:accepted)
        subject.send(:valid_user?)
      end
    end

    context 'when invalid timezone' do
      it 'throws record not found exception 123' do
        account = double('Account', id: 123, organisation_domain: nil, host: nil)
        allow(subject).to receive(:params).and_return(payload({ channel_type: 'SLACK', account_id: account.id, timezone: 'random' }))
        expect(subject).not_to receive(:head).with(:accepted)
        subject.send(:set_time_zone)
      end
    end

    context 'when invalid account' do
      it 'throws record not found exception' do
        account = double('Account', id: 123, organisation_domain: nil, host: nil)
        allow(subject).to receive(:params).and_return(payload({ channel_type: 'SLACK', account_id: account.id, timezone: 'random' }))
        allow(subject).to receive(:render_base_error).and_return('error')
        expect(subject).not_to receive(:head).with(:accepted)
        subject.send(:record_not_found, StandardError.new('invalid account'), Exception.new('invalid account'))
      end
    end
  end

  describe 'SERVICE_BOT_APPS action_id resolvers' do
    let(:resolvers) { described_class::SERVICE_BOT_APPS }

    it 'resolves the SLACK action_id from action_block.action_id' do
      params = { action_block: { action_id: 'FS_SLACK_ACTION' } }.with_indifferent_access
      expect(resolvers['SLACK'][:action_id].call(params)).to eq('FS_SLACK_ACTION')
    end

    it 'resolves the MS_TEAMS action_id from the task/submit payload' do
      params = {
        action_block: { payload: { value: { action_id: 'FS_MSTEAMS_ACTION' } } }
      }.with_indifferent_access
      expect(resolvers['MS_TEAMS'][:action_id].call(params)).to eq('FS_MSTEAMS_ACTION')
    end

    it 'falls back to value.data.action_id for MS_TEAMS adaptive card submits' do
      params = {
        action_block: { payload: { value: { data: { action_id: 'FS_MSTEAMS_DATA_ACTION' } } } }
      }.with_indifferent_access
      expect(resolvers['MS_TEAMS'][:action_id].call(params)).to eq('FS_MSTEAMS_DATA_ACTION')
    end

    it 'resolves the GCHAT action_id from action_block.action_id' do
      params = { action_block: { action_id: 'FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM' } }.with_indifferent_access
      expect(resolvers['GCHAT'][:action_id].call(params)).to eq('FS_SERVICE_BOT_GCHAT_OPEN_APPROVE_MODAL_IN_DM')
    end
  end
end
