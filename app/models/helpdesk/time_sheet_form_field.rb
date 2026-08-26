# frozen_string_literal: true
class Helpdesk::TimeSheetFormField
  include ::Formserv::FormField
  include ::Formserv::CentralService

  inherits_field field_choice_class: 'Helpdesk::TimeSheetFormFieldChoice', form_id: 'time_sheet_form_id'
  alias required_for_agent required

  include ::Formserv::FormFieldOverridableMethods

  before_save :trim_label, if: Proc.new { label.length > 255 }
  after_save :hard_delete, if: :deleted?

  central_publishable central_target: :time_sheet_field, blueprint: Helpdesk::TimeSheetFormFieldBlueprint, formserv: true

  FIELD_NAME_TO_TRANSLATION = {
    task_id: 'itil.time_sheets.form.task',
    workable_id: 'itil.time_sheets.form.task',
    user_id: 'helpdesk.time_sheets.form.agent',
    time_spent: 'custom_reports.graph.tickets.aggregate_on.time_spent',
    note: 'helpdesk.time_sheets.form.note',
    billable: 'helpdesk.time_sheets.form.billing_hours',
    executed_at: 'helpdesk.time_sheets.started_at',
    end_time: 'helpdesk.time_sheets.end_time',
    work_type: 'helpdesk.time_sheets.form.work_type',
  }

  def label
    if name.blank? || (name =~ /^cf/) || custom?
      @label
    else
      I18n.t(FIELD_NAME_TO_TRANSLATION[name.to_sym])
    end
  end

  # overridden
  def choices
    (super || []).each do |choice|
      choice.translated_value = CustomTranslate.label(choice.value)
    end
  end

  def hard_delete
    super({mod: 'time_sheet', klass: 'Helpdesk::TimeSheetFieldData', klass_text_field: 'Helpdesk::TimeSheetTextFieldData'})
  end

  def choices_id_to_value
    @choices_id_to_value ||= choices.each_with_object({}) { |choice, res| res[choice.id.to_i] = choice.value }
  end

  def choices_value_to_id
    @choices_value_to_id ||= choices_id_to_value.invert
  end

  def custom_translatable?
    !default?
  end
end
