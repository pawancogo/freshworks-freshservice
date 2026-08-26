# frozen_string_literal: true
class Helpdesk::TimeSheetFormFieldChoice
  include ::Formserv::FormFieldChoice
  include ::Formserv::CentralService

  central_publishable central_target: :timesheet_picklist_value, blueprint: TimeSheetFieldChoiceBlueprint, formserv: true

  after_delete :push_to_central, :clear_data_table, if: :field_id

  attr_accessor :translated_value

  def push_to_central
    self.central_v2_operation = :destroy
    push_to_central_v2
  end

  def clear_data_table
    column_name = Account.current.time_sheet_form.find_field_by(:id, field_id).column_name
    SidekiqWorker.enqueue(FormservFields::NullifyFormservChoiceValue, { mod: :time_sheet, column_name: column_name, choice_id: id.to_i, klass: 'Helpdesk::TimeSheetFieldData' })
  end
end
