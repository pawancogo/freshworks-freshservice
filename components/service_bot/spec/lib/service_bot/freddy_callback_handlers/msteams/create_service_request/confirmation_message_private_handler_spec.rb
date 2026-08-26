# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::CreateServiceRequest::ConfirmationMessagePrivateHandler, type: :unit do
  let(:params) do
    {
      channel_context: {
        scope: 'GROUP',
        user_email: 'agent@example.com',
        channel_type: 'MS_TEAMS',
        group_id: '7839866231326603920'
      },
      ticket: { id: 1 }
    }.with_indifferent_access
  end

  before do
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))
    allow(ServiceBot::Msteams::SrCreatedMessage).to receive(:new).and_return(instance_double(ServiceBot::Msteams::SrCreatedMessage, call: true))
    allow(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new)
      .and_return(instance_double(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder, call: 'ctx'))
    allow(Account.current).to receive(:conversational_support_in_msteams_channel?).and_return(false)
    allow(User).to receive(:current).and_return(double('User', id: 42))
    allow(BaseRedis).to receive(:set_key_and_expiry)
  end

  it 'invokes FreddyContextSwitchEvent' do
    ctx_event = instance_double(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent, call: true)
    expect(ServiceBot::FreddyCallbackHandlers::FreddyContextSwitchEvent).to receive(:new).with(params: params).and_return(ctx_event)

    described_class.new(params: params).call
  end

  it 'does not store va scope-switch metadata' do
    expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)

    described_class.new(params: params).call
  end
end
