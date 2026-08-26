# frozen_string_literal: true

module PlanningConcern
  extend ActiveSupport::Concern
  include DurationConcern
  include FormatDates
  include Workload::Constants
  include Workload::HandleEntityDeleteToggleHelper
  include Workload::AdjustPlannedDatesHelper

  MAX_EFFORT = 2**31
  WLM_FIELDS = %w( planned_start_date planned_end_date planned_effort sync_wlm)
  WLM_SCHEDULER_FIELDS = %w(planned_start_date_date planned_start_date_time planned_end_date_date planned_end_date_time planned_effort sync_wlm)
  WLM_MODULES = %i( tickets problems changes itil_tasks releases project_tasks )

  included do
    duration_attributes :planned_effort, :int_tc03

    attr_accessor :sync_wlm

    scope :planned, -> { where(planned: true) }
    scope :unplanned, -> { where(planned: false) }

    before_validation :form_dates
    validate :date_validation

    validate :planned_effort_value

    before_save :set_planned
    before_save :change_planned_dates, if: -> { Account.current.workload_management_enabled? && entity_resolved? }
    after_commit :create_workload_data, on: :create, if: :workload_enabled?
    # Schema Less Ticket changes are handled in the ticket model
    after_commit :update_workload_data, on: :update, if: -> { planning_attributes_changed? && workload_enabled? && !model_name.eql?('Helpdesk::SchemaLessTicket') }
    after_commit :destroy_workload_data, on: :destroy

    has_many :workload_data, ->(entity) { where(entity_type: entity.send(:entity_type)) }, class_name: 'ResourceCalendar', foreign_key: 'entity_id', dependent: :delete_all

    private

    # in rails 5, actual value gets tracked in model_changes on the method, not the one passed to the setter.
    # NOTE - duplicated in ticket/callbacks#collect_model_changes as planning concern is included in schema_less_ticket
    # so @central_changes isn't available here for direct manipulation in case of tickets
    # also, we use a different column for tickets as opposed to the other modules
    def human_readable_planned_effort_in_model_changes
      return unless @central_changes && @central_changes.key?(:planned_effort) && @central_changes[:planned_effort].last

      @central_changes[:planned_effort][1] = minutes_to_duration(@central_changes[:planned_effort][1])
    end

    def set_planned
      self.planned = (planned_start_date.present? && planned_end_date.present? && planned_effort.present?)
      return true
    end

    def planned_effort_value
      return if model_name.eql?('Helpdesk::SchemaLessTicket')
      errors.add(:planned_effort, I18n.t('errors.maximum_effort_limit')) if planned_effort_in_minutes.to_i >= MAX_EFFORT
    end

    def create_workload_data
      return unless required_attributes_present? && !deleted
      return if self.class.name.to_sym == WLM_ENTITY_TYPE_CLASS_MAP[:Task] && taskable_type == 'Project'
      if sync_wlm
        Workload::ConstructResourceCalendar.new.perform(resource_calendar_args)
      else
        SidekiqWorker.enqueue(Workload::ConstructResourceCalendar, resource_calendar_args)
      end
    end

    def update_workload_data
      handle_entity_soft_delete if deleted_toggled? && self.class.name.to_sym != WLM_ENTITY_TYPE_CLASS_MAP[:Task]
      resource_calendar_data.delete_all if dates_changed? || entity_unassigned? || (deleted_toggled? && deleted)
      create_workload_data
    end

    def destroy_workload_data
      workload_data.delete_all if required_attributes_present?
    end

    # planning_attributes -> effort, planned_start_date, planned_end_date, owner_id, deleted
    def planning_attributes_changed?
      changed = (previous_changes.keys & %w[planned_start_date planned_end_date planned_effort owner_id]).present?
      changed ||= deleted_toggled?
      changed
    end

    def required_attributes_present?
      owner_id.present? && (planned_start_date.present? || planned_end_date.present?)
    end

    def dates_changed?
      previous_changes.include?(:planned_start_date) || previous_changes.include?(:planned_end_date)
    end

    def entity_unassigned?
      previous_changes.include?(:owner_id) && owner_id.nil?
    end

    def deleted_toggled?
      previous_changes.include?('deleted')
    end

    def entity_id
      id
    end

    def entity_type
      self.class.name.to_sym
    end

    def resource_calendar_data
      workload_data
    end

    def workload_enabled?
      Account.current.workload_management?
    end

    def resource_calendar_args
      {
        entity_id: entity_id,
        entity_type: entity_type
      }
    end

    def entity_resolved?
      return if model_name.eql?('Helpdesk::SchemaLessTicket')
      return unless status_changed?
      self.class::RESOLVED_STATUSES.include?(status) && !self.class::RESOLVED_STATUSES.include?(changes["status"].first)
    end
  end
end
