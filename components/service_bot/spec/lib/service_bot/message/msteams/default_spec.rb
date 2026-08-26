# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::Message::Msteams::Default do

  def params
    { message: 'message', user_email: @agent.email }
  end

  it 'calls error notifier' do
    expect_any_instance_of(ServiceBot::Message::Msteams::ErrorNotifier).to receive(:call).once
    ServiceBot::Message::Msteams::Default.new(params: params).call
  end
end
