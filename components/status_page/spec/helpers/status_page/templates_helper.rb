# frozen_string_literal: true

module StatusPage
  module TemplatesHelper
    def incident_template_response
      {
        "incident_template": {
          "created_at": Time.zone.now.utc.to_s,
          "description": Faker::Lorem.sentence.truncate(100, omission: '...[TRUNCATED]'),
          "id": Faker::Number.number(digits: 1).to_i,
          "last_used_at": Time.zone.now.utc.to_s,
          "title": Faker::Lorem.sentence.truncate(20),
          "type": 'Incident',
          "updated_at": Time.zone.now.utc.to_s,
          "rendered_title": Faker::Lorem.sentence.truncate(25),
          "rendered_description": Faker::Lorem.sentence.truncate(250, omission: '...[TRUNCATED]')
        }
      }
    end

    def maintenance_template_response
      {
        "maintenance_template": {
          "created_at": Time.zone.now.utc.to_s,
          "description": Faker::Lorem.sentence.truncate(100, omission: '...[TRUNCATED]'),
          "id": Faker::Number.number(digits: 1).to_i,
          "last_used_at": Time.zone.now.utc.to_s,
          "title": Faker::Lorem.sentence.truncate(20),
          "type": 'Maintenance',
          "updated_at": Time.zone.now.utc.to_s,
          "rendered_title": Faker::Lorem.sentence.truncate(25),
          "rendered_description": Faker::Lorem.sentence.truncate(250, omission: '...[TRUNCATED]')
        }
      }
    end
  end
end
