# frozen_string_literal: true

module Ocs
  module ShiftEventsHelper
    private

    def get_shift_events
      wrap_response_object({
        shift_events: [{
          event_end_date_time: (DateTime.now - 1).iso8601,
          event_start_date_time: (DateTime.now + 1).iso8601,
          id: 0,
          user: {
            id: 0,
            name: 'string',
            email: 'string',
            product_user_id: 'string',
            phone: 'string',
            mobile: 'string',
            second_email: 'string'
          },
          overridden: true,
          roster_type: 'PRIMARY',
          shift: {
            id: 0,
            name: 'UK Shift'
          },
          schedule: {
            id: 0,
            name: 'schedule name'
          }
        }]
      })
    end

    def no_shift_events
      wrap_response_object({
        shift_events: []
      })
    end

    def wrap_response_object(json)
      # mimick JSON body
      json = JSON.parse(json.to_json)
      expect_any_instance_of(Oncall::Response).to receive(:ok?).and_return(true)
      expect_any_instance_of(Oncall::Response).to receive(:body).and_return(json)

      Oncall::Response.new(response: nil)
    end
  end
end
