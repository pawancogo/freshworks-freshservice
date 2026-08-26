# frozen_string_literal: true
module EmployeeOnboarding
  class EmployeeOnboardingFormFieldBlueprint < ApplicationBlueprint
    extend ::Itil::BlueprintHelpers::LookupField

    view :central_skeleton do
      fields :label, :column_name, :name, :field_type
      field :actor_id, name: :actor_id
      field(:association, if: ->(_field_name, field, _options) { field.all_lookup_field? }) { |field| association_hash(field, 'onboarding_requests') }
    end

    view :central_heavy_fields do
      include_view :central_skeleton
    end
  end
end
