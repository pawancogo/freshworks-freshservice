# frozen_string_literal: true
class Itil::ChangeMsValue < ApplicationRecord
  self.table_name = 'itil_change_ms_values'
  self.primary_key = :id

  belongs_to_account

  belongs_to :change, class_name: 'Itil::Change', foreign_key: 'change_id'

  include Itil::MultiSelectModelMethods
end
