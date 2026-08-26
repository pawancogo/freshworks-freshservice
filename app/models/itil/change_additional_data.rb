# frozen_string_literal: true
class Itil::ChangeAdditionalData < ApplicationRecord
  self.table_name = 'itil_change_additional_data'
  self.primary_key = :id

  include UseIndex

  belongs_to_account
  delegate :update_es_index, to: :change, allow_nil: true
  belongs_to :change, class_name: 'Itil::Change', foreign_key: 'change_id'
end
