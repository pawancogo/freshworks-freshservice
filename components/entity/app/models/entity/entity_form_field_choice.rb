# frozen_string_literal: true

module Entity
  class EntityFormFieldChoice
    include ::Formserv::FormFieldChoice
    include ::Formserv::CentralService

    central_publishable central_target: :entity_picklist_value, blueprint: EntityFieldChoiceBlueprint, formserv: true

    after_delete :push_to_central, if: :field_id

    def push_to_central
      self.central_v2_operation = :destroy
      push_to_central_v2
    end
  end
end
