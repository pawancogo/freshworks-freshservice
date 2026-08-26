# frozen_string_literal: true

module Ams
  module AlertNotesHelper
    def parse_alert_notes(data)
      JSON.parse(data.body)['alert_notes']
    end

    def alert_notes_data
      alert_notes = OpenStruct.new
      alert_notes.body = {
        'alert_notes': {
          'id': rand(1..10),
          'alert_id': rand(1..10),
          'account_id': Faker::Name.name,
          'description': Faker::Lorem.paragraph,
          'updated_at': Time.now.utc,
          'created_by': Faker::Name.name
        },
        'meta': {
          'current': 1,
          'next': nil,
          'prev': nil,
          'last': 1,
          'total_count': 1
        }
      }.to_json
      alert_notes
    end

    def update_alert_note_data(id)
      {
        id: id,
        description: Faker::Lorem.paragraph,
        updated_by: Faker::Name.name
      }
    end
  end
end
