# frozen_string_literal: true
class Itil::CustomFormFieldWsMapping < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  self.primary_key = :id
  self.table_name = :itil_custom_form_field_ws_mapping

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  belongs_to :itil_field, class_name: 'Itil::CustomFormField', foreign_key: :field_id, inverse_of: :ws_field_mappings
  belongs_to :problem_field, class_name: 'Itil::ProblemField', foreign_key: :field_id, inverse_of: :ws_field_mappings
  belongs_to :change_field, class_name: 'Itil::ChangeField', foreign_key: :field_id, inverse_of: :ws_field_mappings
  belongs_to :release_field, class_name: 'Itil::ReleaseField', foreign_key: :field_id, inverse_of: :ws_field_mappings
  belongs_to :change_planning_field, class_name: 'Itil::ChangeAnalysisField', foreign_key: :field_id, inverse_of: :ws_field_mappings

  handle_sandbox_operation parent_module: 'itil/custom_form_field', parent_column: :field_id

  def self.mapping_condition
    if Workspace.current.present?
      Workspace.current.display_id
    else
      Workspace.primary_workspace.display_id
    end
  end
end
