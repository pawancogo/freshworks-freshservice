# frozen_string_literal: true

class ResourceCalendar < ApplicationRecord
  self.table_name = 'resource_calendar'
  belongs_to_account
end
