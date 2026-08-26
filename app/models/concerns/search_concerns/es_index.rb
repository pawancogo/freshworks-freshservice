# frozen_string_literal: true
module SearchConcerns
  module EsIndex
  extend ActiveSupport::Concern

  included do
    after_commit :update_es_index, on: :create, unless: -> { instance_of?(Itil::Ticket) || instance_of?(Helpdesk::SchemaLessTicket) }
    after_commit :update_es_on_update, on: :update
    after_commit :update_es_on_destroy, on: :destroy
  end

  REMOVE_MODELS = Set.new(['User', 'Helpdesk::Ticket', 'Solution::Article', 'Helpdesk::Tag',
  'Admin::CannedResponses::Response', 'ScenarioAutomation', 'Itil::Problem', 'Itil::Change', 'Itil::Release',
          'Itil::Note', 'Cmdb::ConfigItem', 'Catalog::Item', 'Cmdb::Contract',
          'Itil::CustomReport', 'Catalog::RequestedItem', 'Itil::ItTask']).freeze

  UPDATE_ON_DESTROY_MODELS = Set.new(['User', 'UserEmail', 'Itil::ProblemCause', 'Itil::ProblemImpact', 'Itil::ProblemSymptom',
          'Itil::ChangeReason', 'Itil::ChangeImpact', 'Itil::ChangePlan', 'Itil::BackoutPlan',
          'Itil::BuildPlan', 'Itil::TestPlan']).freeze

  private

  def es_index_fields_changed?
    true
  end

  def es_force_count_write?
    false
  end

  def update_es_on_update
    update_es_index(es_force_count_write?) if es_index_fields_changed?
  end

  def update_es_on_destroy
    update_es_index if UPDATE_ON_DESTROY_MODELS.include?(self.class.name)
    remove_es_document if REMOVE_MODELS.include?(self.class.name)
  end
  end
end
