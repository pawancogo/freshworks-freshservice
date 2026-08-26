# frozen_string_literal: true

module CommunicationChannelHelper
  def create_communication_channel(account, communication, options = {})
    communication_channel = FactoryBot.build(:communication_channel)
    communication_channel.account_id = account.id
    communication_channel.communication_id = communication.id
    communication_channel.notifiers = options[:notifiers] || sample_notifiers
    communication_channel.channel_type = options[:channel_type] || :email
    communication_channel.save(validate: false)
    communication_channel
  end

  def sample_notifiers(options = {})
    [
      {
        id: options[:id] || Faker::Number.number(digits: 5).to_i,
        type: options[:type] || Communication::Constants::NOTIFIER_TYPES_BY_NAME['email'],
        address: options[:email] || Faker::Internet.email
      }
    ]
  end
end
