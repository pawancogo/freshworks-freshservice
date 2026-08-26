# frozen_string_literal: true
class Cmdb::ApplicationFormFieldChoice
  include ::Formserv::FormFieldChoice
  include ::Formserv::CentralService
  include ::FormFieldConcerns::FieldChoiceConfiguration

  central_publishable central_target: :cmdb_application_picklist_value, blueprint: Software::ApplicationFormFieldChoiceBlueprint, formserv: true

  after_delete :push_to_central, :clear_data_table, if: :field_id

  def push_to_central
    self.central_v2_operation = :destroy
    push_to_central_v2
  end

  def clear_data_table
    column_name = Account.current.cmdb_application_form.find_field_by(:id, field_id).column_name
    SidekiqWorker.enqueue(FormservFields::NullifyFormservChoiceValue, { mod: :cmdb_application, column_name: column_name, choice_id: id.to_i, klass: 'Cmdb::ApplicationFieldData' })
  end
end
