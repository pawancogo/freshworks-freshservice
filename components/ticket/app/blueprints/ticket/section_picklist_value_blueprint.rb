# frozen_string_literal: true
module Ticket
  class SectionPicklistValueBlueprint < ApplicationBlueprint
    view :config_export do
      field(:picklist_api_name) { |s| s.ticket_picklist_value&.api_name }
    end
  end
end
