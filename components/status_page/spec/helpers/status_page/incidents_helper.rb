# frozen_string_literal: true

module StatusPage
  module IncidentsHelper
    def incident_response
      id = Faker::Number.number(digits: 1).to_i
      {
        "incident": {
          "created_at": Time.zone.now.utc.to_s,
          "description": Faker::Lorem.sentence,
          "ended_at": nil,
          "human_display_id": "#SPI-#{id}",
          "id": id,
          "impacted_services": [
            {
              "id": Faker::Number.number(digits: 3).to_i,
              "status": 30
            }
          ],
          "started_at": Time.zone.now.utc.to_s,
          "status": 1,
          "title": Faker::Lorem.sentence,
          "updated_at": Time.zone.now.utc.to_s,
          "user_id": Faker::Number.number(digits: 2).to_i,
        }
      }
    end

    def incident_params
      {
        "title": Faker::Lorem.sentence,
        "description": Faker::Lorem.sentence,
        "started_at": Time.zone.now.utc.to_s,
        "impacted_services": [
          {
            "id": Faker::Number.number(digits: 3).to_i,
            "status": 30
          }
        ]
      }
    end

    def incident_resolve_params
      {
        "status": 2,
        "impacted_services": [
          {
            "id": Faker::Number.number(digits: 3).to_i,
            "status": 20
          }
        ]
      }
    end
  end
end
