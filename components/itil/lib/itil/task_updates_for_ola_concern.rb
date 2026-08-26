# frozen_string_literal: true
module Itil::TaskUpdatesForOlaConcern
  extend ActiveSupport::Concern
  included do
    before_update Proc.new { @task_to_be_updated_for_ola = true }, if: :changed_condition_for_ola_match?
    after_commit :update_tasks_for_olas, on: :update, if: -> { @task_to_be_updated_for_ola }
  end

  def update_tasks_for_olas
    SidekiqWorker.enqueue(Itil::TaskUpdatesForOla, {
      account_id: Account.current.id,
      taskable_id: id,
      taskable_type: self.class.name
    })
  end

  private

  def changed_condition_for_ola_match?
    get_ola_calculation_fields.each do |field|
      is_field_changed = field.is_default_field? ? safe_send("#{field.field_name}_changed?") : model_changes[(field.column_name || field.prefered_ff_col).to_s.to_sym].present?
      return is_field_changed if is_field_changed.eql?(true)
    end
  end

  def get_ola_calculation_fields
    fields = Account.current.safe_send("#{self.class.name.demodulize.downcase}_fields_from_cache")
    ignore_field_type = BusinessRules::FilterComponentHelper::IGNORE_FIELD_LIST['api_ola_policy']
    total_fields = []
    fields.each do |field|
      field_type = field.field_type.to_s
      next if field.deleted || ignore_field_type.include?(field_type)
      total_fields << field
      total_fields = total_fields + get_nested_fields(field) if Helpdesk::TicketField::ALL_NESTED_FIELDS.include?(field_type)
    end
    total_fields
  end

  def get_nested_fields(field)
    is_a?(Helpdesk::Ticket) ? field.nested_ticket_fields.to_a : field.nested_fields.to_a
  end
end
