# frozen_string_literal: true

module Ticket
  module PostIncidentReportHelper
    def post_incident_report_params(ticket_id)
      {
        subject: Faker::Lorem.sentence,
        content_html: '<p>Hello World!</p>',
        ticket_id: ticket_id
      }
    end
  end
end
