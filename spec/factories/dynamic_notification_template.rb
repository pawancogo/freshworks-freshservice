# frozen_string_literal: true
FactoryBot.define do
  factory :dynamic_notification_template, class: DynamicNotificationTemplate do
    language { |params| params[:language] || DynamicNotificationTemplate::LANGUAGE_MAP[:cs] }
    subject { Faker::Lorem.word }
    description { Faker::Lorem.sentence }
    email_notification_id { |params| params[:email_notification_id] }
    category { |params| params[:category] || DynamicNotificationTemplate::CATEGORIES[:agent] }
    outdated { false }
  end
end
