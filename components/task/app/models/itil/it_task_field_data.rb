# frozen_string_literal: true
class Itil::ItTaskFieldData < ApplicationRecord
  self.table_name = 'itil_task_field_data'
  self.primary_key = :id

  belongs_to_account


  stores_field_data parent_id: 'it_task_id', parent_class: 'Itil::ItTask', parent_name: 'it_task',
    form_id: 'it_task_form_id', form_class: 'Itil::ItTaskForm', form_name: 'it_task_form'

end
