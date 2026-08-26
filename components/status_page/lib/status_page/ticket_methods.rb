# frozen_string_literal: true

module StatusPage
  module TicketMethods
    extend ActiveSupport::Concern

    included do
      before_update :handle_status_page_publish
    end

    def status_page_ticket?
      account.features_included?(:status_page) && (incident? || major_incident?)
    end

    private

    def handle_status_page_publish
      return unless @model_changes.key?(Helpdesk::SchemaLessTicket.status_page_ref_id)
      @model_changes[:status_page_ref_id] = @model_changes.delete(Helpdesk::SchemaLessTicket.status_page_ref_id)
    end
  end
end
