# frozen_string_literal: true
FactoryBot.define do
  factory :communication, class: Communication::CommunicationMessage do
    subject { Faker::Lorem.sentence(word_count: 5) }
    message { Faker::Lorem.sentence(word_count: 10) }
    sender_id { Faker::Number.number(digits: 5).to_i }
    sender_email { Faker::Internet.email }
    object_type { 'tickets' }

    factory :communication_with_channel do
      transient do
        channel_type { 'email' } # Default to email, but allows override
      end

      after(:build) do |communication, evaluator|
        communication.communication_channels << FactoryBot.build(:communication_channel, communication: communication, channel_type: evaluator.channel_type)
      end
    end
  end

  factory :communication_channel, class: Communication::CommunicationChannel do
    notifiers { [{ id: Faker::Number.number(digits: 5).to_i, type: 'Agent', address: 'ashtyn@huels.biz' }] }
    channel_type { 'email' }
  end
end
