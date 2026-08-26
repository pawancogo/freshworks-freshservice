# frozen_string_literal: true

module Problem
  module Services
    module BusinessRule
      module Constants
        ENTITY_SERIALIZER_FIELDS = [
          :status, :impact, :priority, :group_id, :subject,
          :workspace_id, :department_id, :category, :description_html,
          :solution, :workaround, :email, :custom_field_attributes,
          :problem_cause, :problem_symptom, :problem_impact, :owner_id, :config_item_ids,
          :requester_id, :planned_start_date, :planned_end_date, :planned_effort, :sub_category,
          :item_category, :attachment_ids, :due_by
        ].freeze
      end
    end
  end
end
