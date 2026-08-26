# frozen_string_literal: true
class Itil::FieldChoiceWsMapping < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  self.primary_key = :id
  self.table_name = :itil_picklist_ws_mapping

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  belongs_to :itil_custom_field, class_name: "Itil::CustomFormField", inverse_of: :field_choice_ws_mappings, foreign_key: :field_id

  handle_sandbox_operation parent_module: 'itil/custom_form_field', parent_column: :field_id

  def enabled_choices=(val)
    self[:choice_options] = {enabled_choices: val}.to_json
  end

  def enabled_choices
    value = self[:choice_options]
    if value.present?
      parsed_value = value.is_a?(String) ? JSON.parse(value)['enabled_choices'] : value['enabled_choices']
    end
    parsed_value
  end
end
