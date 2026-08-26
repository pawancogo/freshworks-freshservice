# frozen_string_literal: true
module Helpdesk
  class TicketArchivedForm < ApplicationRecord
    include Archival::LegoUtil
    self.primary_key = :id
    self.table_name = :service_forms

    default_scope { where(module_id: FormService::Constants::FORM_MODULES[:ticket_archival]) }

    after_destroy :remove_lego_entity

    belongs_to :account

    def remove_lego_entity
      delete_lego_entity(service_form_id)
    end
  end
end
