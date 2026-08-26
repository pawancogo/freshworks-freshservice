# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::NotHelpfulFollowUp, type: :unit do
  # Mixin is consumed via +DmScope::No+ / +GroupScope::No+. Build a minimal includer that provides the
  # +channel_context+ and +preserved_context+ helpers those real handlers get from
  # +ExperienceHandler::Gchat::ChannelContext+.
  let(:includer_class) do
    Class.new do
      include ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::NotHelpfulFollowUp

      attr_accessor :stubbed_channel_context, :stubbed_preserved_context

      def channel_context
        stubbed_channel_context
      end

      def preserved_context
        stubbed_preserved_context
      end
    end
  end

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://portal.example.com/support/tickets/new')
  end

  let(:base_channel_context) do
    {
      channel_type: 'gchat',
      channel_thread_id: 'thread-1',
      realm_workspace_id: 'spaces/AAAA',
      group_id: 'group-1',
      user_email: @agent.email
    }
  end

  let(:preserved_context) do
    {
      'query_text' => 'printer not working',
      'trace_id' => 'trace-abc',
      'conversation_id' => 'conv-xyz'
    }
  end

  subject(:instance) do
    includer_class.new.tap do |i|
      i.stubbed_channel_context = base_channel_context
      i.stubbed_preserved_context = preserved_context
    end
  end

  describe '#post_not_helpful_follow_up' do
    let(:post_message_double) { instance_double(ServiceBot::Actions::PostMessage, call: true) }

    before { allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double) }

    it 'POSTs the not-helpful card via PostMessage in DM scope' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: hash_including(:realm, :body)).and_return(post_message_double)
      expect(post_message_double).to receive(:call)
      instance.send(:post_not_helpful_follow_up, group_scope: false)
    end

    it 'POSTs the not-helpful card via PostMessage in GROUP scope too (no flag gating)' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
      expect(post_message_double).to receive(:call)
      instance.send(:post_not_helpful_follow_up, group_scope: true)
    end
  end

  describe '#not_helpful_payload' do
    it 'renders the gchat_static_raise_a_ticket template' do
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(template: :gchat_static_raise_a_ticket)
      ).and_call_original
      # Gchat experience_response / payload flows rely on real block-kit files, so stub the render
      # step once we've asserted the template pick.
      allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:channel_payload).and_return({ realm: 'gchat', body: {} })
      allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:dm_payload).and_return({ realm: 'gchat', body: {} })
      instance.send(:not_helpful_payload, group_scope: false)
    end

    it 'chooses dm_payload in DM scope' do
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory)
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      expect(factory).to receive(:dm_payload).and_return(:dm_payload_value)
      expect(factory).not_to receive(:channel_payload)
      expect(instance.send(:not_helpful_payload, group_scope: false)).to eq(:dm_payload_value)
    end

    it 'chooses channel_payload in GROUP scope' do
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory)
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      expect(factory).to receive(:channel_payload).and_return(:channel_payload_value)
      expect(factory).not_to receive(:dm_payload)
      expect(instance.send(:not_helpful_payload, group_scope: true)).to eq(:channel_payload_value)
    end
  end

  describe '#not_helpful_context' do
    it 'returns channel_context unchanged in GROUP scope' do
      expect(instance.send(:not_helpful_context, group_scope: true)).to eq(base_channel_context)
    end

    it 'copies channel_thread_id into dm_thread_id in DM scope so the follow-up threads under the DM' do
      dm_context = instance.send(:not_helpful_context, group_scope: false)
      expect(dm_context[:dm_thread_id]).to eq('thread-1')
      expect(dm_context[:channel_thread_id]).to eq('thread-1')
    end
  end

  describe '#not_helpful_template_params' do
    it 'builds the portal URL with the preserved trace_id / conversation_id / query_text' do
      expect(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).with(
        hash_including(
          user: @agent,
          query_text: 'printer not working',
          trace_id: 'trace-abc',
          conversation_id: 'conv-xyz',
          is_helpful: false
        )
      ).and_return('https://portal.example.com/support/tickets/new')
      instance.send(:not_helpful_template_params)
    end

    it 'returns the not_helpful_feedback i18n message and portal URL' do
      params = instance.send(:not_helpful_template_params)
      expect(params[:message]).to eq(I18n.t('answer_bot.templates.not_helpful_feedback'))
      expect(params[:raise_ticket_portal_url]).to eq('https://portal.example.com/support/tickets/new')
    end
  end

  describe 'TEMPLATE constant' do
    # Pinned: product depends on the +gchat_static_raise_a_ticket+ card layout (openLink button) for
    # the thumbs-down follow-up.
    it 'points to gchat_static_raise_a_ticket' do
      expect(described_class::TEMPLATE).to eq(:gchat_static_raise_a_ticket)
    end
  end
end
