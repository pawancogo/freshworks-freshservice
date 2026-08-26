# frozen_string_literal: true

class FormservFieldIdGenerator < ApplicationRecord
  self.table_name = 'formserv_field_id_generator'
  self.primary_key = :id

  belongs_to_account
end
