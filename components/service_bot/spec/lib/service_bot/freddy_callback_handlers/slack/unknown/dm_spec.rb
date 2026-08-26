# frozen_string_literal: true

require 'spec_helper'
require_relative '../../dm_params_helpers.rb'
RSpec.describe ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm do
  include DmParamsHelper

  describe 'unknown intent' do
    context 'when intent type is service items' do
      it 'calls no service items handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoServiceItems).to receive(:call).and_return('success')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm.new(params: dm_params({intent_type: 'service_items'})).call).to eq('success')
      end
    end

    context 'when intent type is solution articles' do
      it 'calls no solution articles handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoSolutionArticles).to receive(:call).and_return('success')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm.new(params: dm_params({intent_type: 'solution_articles'})).call).to eq('success')
      end
    end

    context 'when intent type is hybrid' do
      it 'calls hybrid handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::NoHybridResults).to receive(:call).and_return('success')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm.new(params: dm_params({intent_type: 'hybrid'})).call).to eq('success')
      end
    end

    context 'when intent type is unknown' do
      it 'calls default handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default).to receive(:call).and_return('success')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm.new(params: dm_params({intent_type: 'unknown'})).call).to eq('success')
      end
    end

    context 'when intent type is gibberish' do
      it 'calls default handler' do
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm::Default).to receive(:call).and_return('success')
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm.new(params: dm_params({intent_type: 'unknown'})).call).to eq('success')
      end
    end

    context 'when in non enterprise' do
      it 'call post lower plan error' do
        @agent.make_current
        allow_any_instance_of(Account).to receive(:virtual_agent_with_esm?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
        dm = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm.new(params: dm_params({intent_type: 'unknown'}))
        expect(dm.call).to eq 'success'
      end
    end

    context 'when status is NO_CONVERSATION_FOUND' do
      it 'drops the message' do
        @agent.make_current
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).never
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm.new(params: dm_params(status: 'NO_CONVERSATION_FOUND')).call).to be nil
      end
    end

    context 'when status is DEACTIVATED_CONVERSATION' do
      it 'drops the message' do
        @agent.make_current
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).never
        expect(ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm.new(params: dm_params(status: 'DEACTIVATED_CONVERSATION')).call).to be nil
      end
    end
    context 'when handle_agent_handover returns true' do
      it 'returns early and does not post any message' do
        @agent.make_current
        handler = ServiceBot::FreddyCallbackHandlers::Slack::Unknown::Dm.new(params: dm_params({ intent_type: 'unknown' }))
        allow(handler).to receive(:handle_agent_handover).with('dm', dm_params({ intent_type: 'unknown' })).and_return(true)

        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        expect(handler.call).to be_nil
      end
    end
  end
end
