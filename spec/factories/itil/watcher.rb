# frozen_string_literal: true
FactoryBot.define do
  factory :watcher, class: Itil::Watcher do
    watchable_id { '1' }
    watchable_type { 'Itil::Problem' }
    user_id { '2' }
  end
end
