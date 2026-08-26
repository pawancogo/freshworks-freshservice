# frozen_string_literal: true
FactoryBot.define do
  factory :itil_change_window, class: Itil::ChangeWindow do
    name { Faker::Lorem.word }
    description { Faker::Lorem.sentence(word_count: 3) }
    start_time { Time.zone.now }
    end_time { Time.zone.now + 1.hour }
    locked { 0 }
  end

  factory :itil_change_event, class: Itil::ChangeEvent do
    event_type { Itil::ChangeEvent::EVENT_TYPES[:cab_meeting] }
    additional_info {}
    reminder_info {}
    criteria {}
  end
end
