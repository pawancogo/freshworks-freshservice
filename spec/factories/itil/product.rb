# frozen_string_literal: true
FactoryBot.define do
  factory :itil_product, class: Itil::Product do
    name { Faker::Lorem.characters(number: 30) }
    description { Faker::Lorem.sentences(number: 3) }
    description_html { "<div>#{Faker::Lorem.sentences(number: 3)}</div>" }
    manufacturer { Faker::Lorem.words.join }
    ci_type_id { Account.current.ci_types.ids.sample }
  end
end
