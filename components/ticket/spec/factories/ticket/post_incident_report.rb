# frozen_string_literal: true

FactoryBot.define do
  factory :post_incident_report, class: Helpdesk::PostIncidentReport do
    subject { Faker::Lorem.characters }
    content_html { '<p>Hello World</p>' }
  end
end
