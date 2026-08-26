# frozen_string_literal: true

class FormservFieldChoiceIdGenerator < ApplicationRecord
  self.table_name = 'formserv_field_choice_id_generator'
  self.primary_key = :id

  belongs_to_account

  validates :display_id, presence: true
end
