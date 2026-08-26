# frozen_string_literal: true
FactoryBot.define do
  factory :contact_field do
    field_type { 'custom_text' }
    # Unique on (account_id, contact_form_id, name) / api_name; Faker::Lorem.word is a tiny pool.
    name { "cf_#{SecureRandom.hex(8)}" }
    label { "Contact field #{SecureRandom.hex(6)}" }
    label_in_portal { label }
    position { 1 }
    visible_in_portal { true }
    editable_in_portal { true }
    required_in_portal { false }
  end
end
