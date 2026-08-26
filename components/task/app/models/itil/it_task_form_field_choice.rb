# frozen_string_literal: true
class Itil::ItTaskFormFieldChoice
  include ::Formserv::FormFieldChoice
  include ::Formserv::CentralService
  include Itil::ItTaskStatusChoiceConcern
  include ::FormFieldConcerns::FieldChoiceConfiguration

  attr_accessor :service_form_id, :module_id, :choices_options
  attr_writer :translated_value

  central_publishable central_target: :it_task_picklist_value, blueprint: Itil::ItTaskFieldChoiceBlueprint, formserv: true

  after_delete :push_to_central, :clear_data_table, if: :field_id

  def push_to_central
    self.central_v2_operation = :destroy
    push_to_central_v2
  end

  def clear_data_table
    column_name = Account.current.send("#{parent_module}_form").find_field_by(:id, field_id).column_name
    SidekiqWorker.enqueue(FormservFields::NullifyFormservChoiceValue, { mod: parent_module, column_name: column_name, choice_id: id.to_i, klass: 'Itil::ItTaskFieldData' })
  end

  def parent_module
    FormService::Constants::FORM_MODULES.key(module_id)
  end

  def translated_value(default = false)
    default ? I18n.t(Itil::ItTaskFormField::FIELD_CHOICES_TO_TRANSLATION[value&.parameterize('_').to_sym], default: CustomTranslate.label(value)) : CustomTranslate.label(value)
  end
end
