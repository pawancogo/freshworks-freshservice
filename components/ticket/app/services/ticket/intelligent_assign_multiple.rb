# frozen_string_literal: true
module Ticket
  class IntelligentAssignMultiple < ApplicationService
    attr_reader :ticket_ids

    def initialize(ticket_ids)
      @ticket_ids = ticket_ids
    end

    def call
      enqueue_intelligent_assign_workers
    end

    private

    def enqueue_intelligent_assign_workers
      SidekiqWorker.enqueue(Ticket::IntelligentAssignBulkWorker, ticket_ids: ticket_ids)
      true
    end
  end
end
