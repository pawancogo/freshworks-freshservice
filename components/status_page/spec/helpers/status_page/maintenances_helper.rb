# frozen_string_literal: true

module StatusPage
  module MaintenancesHelper
    def maintenance_response
      id = Faker::Number.number(digits: 1).to_i
      title = Faker::Lorem.sentence
      timestamp = Time.zone.now.utc.to_s
      {
        "maintenance": {
          "created_at": timestamp,
          "description": title,
          "ended_at": 1.day.from_now.utc.to_s,
          "human_display_id": "#SPM-#{id}",
          "id": id,
          "impacted_services": impacted_services,
          "notifications": notifications,
          "started_at": Time.zone.now.utc.to_s,
          "status": 0,
          "title": title,
          "updated_at": timestamp,
          "user_id": Faker::Number.number(digits: 2).to_i
        }
      }
    end

    def impacted_services
      [
        {
          "id": Faker::Number.number(digits: 3).to_i,
          "status": 5
        }
      ]
    end

    def notifications
      [
        {
          "id": Faker::Number.number(digits: 1).to_i,
          "options": nil,
          "trigger": 'on_start'
        }
      ]
    end

    def maintenance_create_params
      {
        "description": Faker::Lorem.sentence,
        "ended_at": 1.day.from_now.utc.to_s,
        "impacted_services": [Faker::Number.number(digits: 3).to_i],
        "notifications": [
          {
            "options": {
              "value": 1440
            },
            "trigger": 2
          },
          {
            "options": {
              "value": 60
            },
            "trigger": 2
          },
          {
            "trigger": 1
          },
          {
            "trigger": 3
          }
        ],
        "started_at": Time.zone.now.utc.to_s,
        "title": Faker::Lorem.sentence
      }
    end

    def maintenance_update_params
      {
        "title": Faker::Lorem.sentence,
        "description": Faker::Lorem.sentence,
        "started_at": Time.zone.now.utc.to_s,
        "ended_at": 1.day.from_now.utc.to_s,
        "notifications": [
          {
            "trigger": 2,
            "options": {
              "value": 60
            }
          },
          {
            "trigger": 3
          }
        ],
        "impacted_services": []
      }
    end
  end
end
