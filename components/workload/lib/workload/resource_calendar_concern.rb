# frozen_string_literal: true

module Workload::ResourceCalendarConcern
  extend ActiveSupport::Concern
  include Workload::Constants
  include Workload::HandleEntityDeleteToggleHelper
  include Workload::AdjustPlannedDatesHelper

  included do
    has_many :workload_data, ->(entity) { where(entity_type: entity.class.name) }, class_name: "ResourceCalendar", foreign_key: 'entity_id', dependent: :delete_all

    after_commit :update_ticket_workload_data, on: :update, if: -> { Account.current.workload_management? }
    before_save :change_planned_dates, if: -> { Account.current.workload_management_enabled? && entity_resolved? }

    def update_ticket_workload_data
      schema_less_ticket.send(:update_workload_data) if schema_less_ticket.send(:planning_attributes_changed?)
      return unless previous_changes.include?('deleted')
      handle_entity_soft_delete
      workload_data.delete_all if deleted
      schema_less_ticket.send(:create_workload_data) unless deleted
    end

    def resource_calendar_args
      {
        entity_id: id,
        entity_type: self.class.name
      }
    end

    def entity_resolved?
      return unless status_changed?
      Helpdesk::Ticket::RESOLVED_STATUSES.include?(status) && !Helpdesk::Ticket::RESOLVED_STATUSES.include?(changes["status"].first)
    end
  end
end
