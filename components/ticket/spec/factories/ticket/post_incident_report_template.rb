# frozen_string_literal: true

FactoryBot.define do
  factory :post_incident_report_template, class: Helpdesk::PostIncidentReportTemplate do
    template_data { '<div><strong>Incident details</strong></div>' }
    name  { |params| params[:name] || Faker::Lorem.characters(number: 255) }
  end
end
