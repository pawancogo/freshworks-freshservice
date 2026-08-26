# frozen_string_literal: true

module Workflow
  class RiskAssessmentEnqueuer
    attr_reader :entity
    def initialize(entity: nil)
      @entity = entity
    end

    def call
      SidekiqWorker.enqueue(::Change::RiskAssessmentWorker, {
        change_id: change_id,
        account_id: account_id,
        enqueued_at: entity.updated_at.to_f
      })
    end

    private

    def change_id
      entity.id
    end

    def account_id
      Account.current.id
    end
  end
end
