# frozen_string_literal: true
class Itil::ProblemAdditionalData < ApplicationRecord
  self.table_name = 'itil_problem_additional_data'
  self.primary_key = :id

  include Itil::Public::Concerns::AssociationUpdater

  belongs_to_account
  delegate :update_es_index, to: :problem, allow_nil: true
  belongs_to :problem, class_name: 'Itil::Problem'

  handle_associations_updated_at parent_entity: :problem, update_when: true, push_updated_at_to_central: false
end
