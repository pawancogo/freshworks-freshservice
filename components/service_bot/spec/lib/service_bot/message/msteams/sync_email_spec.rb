# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Message::Msteams::SyncEmail do

  def params
    { message: 'message', user_email: @agent.email }
  end

  it 'calls sync email handler and posts error message to channel' do
    expect_any_instance_of(IntegrationServices::Services::Freshchannel::EmailSync).to receive(:call).once
    expect_any_instance_of(ServiceBot::Message::Msteams::ErrorNotifier).to receive(:call).once
    ServiceBot::Message::Msteams::SyncEmail.new(params: params).call
  end
end
