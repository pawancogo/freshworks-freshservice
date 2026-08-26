#frozen_string_literal: true
class Pom::PurchaseOrderFormFieldChoice
  include ::Formserv::FormFieldChoice
  include ::Formserv::CentralService
  include ::FormFieldConcerns::FieldChoiceConfiguration

  central_publishable central_target: :purchase_order_picklist_value, blueprint: Pom::PurchaseOrderFieldChoiceBlueprint, formserv: true

  after_delete :push_to_central, :clear_data_table, if: :field_id

  def push_to_central
    self.central_v2_operation = :destroy
    push_to_central_v2
  end

  def clear_data_table
    column_name = Account.current.purchase_order_form.find_field_by(:id, field_id).column_name
    SidekiqWorker.enqueue(FormservFields::NullifyFormservChoiceValue, { mod: :purchase_order, column_name: column_name, choice_id: id.to_i, klass: 'Pom::PurchaseOrderFieldData' })
  end
end
