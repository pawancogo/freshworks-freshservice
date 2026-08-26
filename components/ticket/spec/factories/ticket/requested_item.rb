# frozen_string_literal: true
FactoryBot.define do
  factory :requested_catalog_item, class: Catalog::RequestedItem do
    remarks { Faker::Lorem.sentence(word_count: 3) }
    is_parent { false }
    quantity { 1 }
    stage { 1 }
  end
end
