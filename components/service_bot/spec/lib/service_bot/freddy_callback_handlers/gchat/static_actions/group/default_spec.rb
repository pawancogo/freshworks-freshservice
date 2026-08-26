# frozen_string_literal: true

require 'spec_helper'
require_relative '../payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::Default, type: :controller do
  include GchatStaticActionsPayloadHelper

  before do
    allow(User).to receive(:current).and_return(instance_double(User, email: 'sample@freshservice.com'))
    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://example.com/raise')
  end

  describe '#call' do
    it 'posts a single channel message using cant_find_anything_template_gchat' do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      described_class.new(params: static_action_params(action: 'unknown_static_action')).call

      expect(ServiceBot::Actions::PostMessage).to have_received(:new).once
      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: hash_including(channel_type: 'gchat'),
        template: :cant_find_anything_template_gchat,
        template_params: hash_including(:message, :raise_ticket_portal_url, :feedback_controls)
      )
    end
  end
end
