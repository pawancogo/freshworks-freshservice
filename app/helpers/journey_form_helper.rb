# frozen_string_literal: true
module JourneyFormHelper
  include ActsAs::Form::ServiceMethods

  def get_journey_form(form_id)
    JSON.parse(form_get(form_id, true))
  end
end
