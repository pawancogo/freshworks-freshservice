# frozen_string_literal: true

class WorkspaceFormFieldChoice
  include ::Formserv::FormFieldChoice
  include ::Formserv::CentralService
  central_publishable central_target: :workspace_picklist_value, blueprint: WorkspaceFieldChoiceBlueprint, formserv: true

  after_delete :push_to_central, :clear_data_table, if: :field_id

  def push_to_central
    self.central_v2_operation = :destroy
    push_to_central_v2
  end

  def clear_data_table
    column_name = Account.current.workspace_form.find_field_by(:id, field_id).column_name
    SidekiqWorker.enqueue(FormservFields::NullifyFormservChoiceValue, { mod: :workspace, column_name: column_name, choice_id: id.to_i, klass: 'WorkspaceFormFieldData' })
  end
end
