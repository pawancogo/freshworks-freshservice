# frozen_string_literal: true

module Communication
  module TicketExtensionMethods
    extend ActiveSupport::Concern

    included do
      after_commit :purge_communications, on: :update, if: :mi_to_inc?
      after_commit :purge_communications_on_destroy, on: :destroy, if: :major_incident?
    end

    private

    # we will destroy communications both when mi is being demoted and when the ticket is being destroyed.
    def purge_communications
      return if communications.blank?

      SidekiqWorker.enqueue(DeleteCommunicationsWorker, {
        object_id: display_id, object_type: 'tickets', workspace_id: workspace_id
      })
    end
    alias_method :purge_communications_on_destroy, :purge_communications
  end
end
