# frozen_string_literal: true
FactoryBot.define do
  factory :dkim_config, class: Admin::DkimConfig do
    email_domain { "#{Faker::Internet.domain_word}.com" }
    dkim_config { nil }
  end
end
