# frozen_string_literal: true

module StatusPage
  module IncidentUpdatesHelper
    def incident_updates_index_response
      updates = []
      2.times { updates << incident_update_response }

      {
        "incident_updates": updates,
        "meta": {
          "current": 1,
          "next": nil,
          "prev": nil,
          "last": 1,
          "total_count": 2
        }
      }
    end

    def incident_update_response
      {
        "created_at": Time.zone.now.utc.to_s,
        "id": Faker::Number.number(digits: 1).to_i,
        "message": Faker::Lorem.sentence,
        "posted_on": Time.zone.now.utc.to_s,
        "updated_at": Time.zone.now.utc.to_s,
        "user_id": Faker::Number.number(digits: 2).to_i,
      }
    end

    def incident_update_show_response
      {
        "incident_update": incident_update_response
      }
    end

    def incident_update_create_params
      {
        "message": Faker::Lorem.sentence,
        "posted_on": Time.zone.now.utc.to_s
      }
    end

    def incident_update_update_params
      {
        "message": Faker::Lorem.sentence
      }
    end
  end
end
