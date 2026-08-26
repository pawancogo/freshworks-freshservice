# frozen_string_literal: true
class Itil::ReleaseAdditionalData < ApplicationRecord
  self.table_name = 'itil_release_additional_data'
  self.primary_key = :id

  belongs_to_account
  delegate :update_es_index, to: :release, allow_nil: true
  belongs_to :release, class_name: 'Itil::Release'
end
