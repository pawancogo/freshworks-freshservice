# frozen_string_literal: true
class Itil::ChangeWindow < ApplicationRecord

  include Change::ChangeWindowHelper
  include Itil::TaskChangeIntegrationMethods
  include Workspace::NonArchivedScope
  include ::UtilityConcerns::CentralService
  include Search::Association::Index

  store_accessor :meta_info, :alert_suppression

  self.primary_key = :id
  self.table_name = "itil_change_windows"
  belongs_to_account
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :change_windows
  belongs_to :change_event ,:class_name => "Itil::ChangeEvent"
  xss_sanitize only:[:name, :description], plain_sanitizer: [:name, :description]

  scope :maintenance_windows, -> { joins(:change_event).where("itil_change_events.event_type": Itil::ChangeEvent::EVENT_TYPES[:maintenance_window])}
  scope :blackout_windows, -> { joins(:change_event).where("itil_change_events.event_type": Itil::ChangeEvent::EVENT_TYPES[:blackout_window])}
  scope :cab_meetings, -> { joins(:change_event).where("itil_change_events.event_type": Itil::ChangeEvent::EVENT_TYPES[:cab_meeting])}

  has_many :cab_agenda, -> { order(:position) }, class_name: "Itil::CabAgenda", foreign_key: "change_window_id", inverse_of: :change_window, dependent: :destroy

  has_many :integrated_resources, class_name: 'Integrations::IntegratedResource', as: 'local_integratable'
  has_many :itil_changes, class_name: 'Itil::Change', foreign_key: :change_window_id
  has_many :visible_changes, -> { active.visible }, class_name: 'Itil::Change', foreign_key: :change_window_id

  has_many :status_page_module_mappings, as: :module, dependent: :delete_all, class_name: 'StatusPage::ModuleMapping', inverse_of: :module
  alias_method :status_page_maintenances, :status_page_module_mappings

  after_update :update_planning_date, if: :update_change_date?
  after_commit :create_calendar_event, on: :create, if: :cab_meeting?
  after_commit :update_calendar_event, on: :update, if: :cab_meeting?
  before_destroy :delete_calendar_event, if: :cab_meeting?
  after_destroy :dissociate_changes

  central_publishable central_target: :change_window, blueprint: Change::ChangeWindowBlueprint

  def maintenance_window?
    change_event.event_type == Itil::ChangeEvent::EVENT_TYPES[:maintenance_window]
  end

  def cab_meeting?
    change_event.event_type == Itil::ChangeEvent::EVENT_TYPES[:cab_meeting]
  end

  def alert_suppression?
    meta_info.nil? ? false : !!alert_suppression
  end

  def to_liquid
    @change_window_drop ||= Change::ChangeWindowDrop.new(self)
  end

  APPS = {
    google_calendar: Itil::Integrations::CabGoogleCalendar,
    office365: Itil::Integrations::CabOfficeCalendar
  }

  def update_google_calendar
    @app.resource ? @app.update : @app.create if change_event.additional_info["add_to_gcal"]
  end

  def calendar_sync_integration_enabled?(installed_app)
    installed_app.configs_cab_meetings
  end

  def workspace
    Workspace.current_workspace(workspace_id)
  end

  private

  def update_change_date?
    maintenance_window? && (saved_changes.key?(:start_time) || saved_changes.key?(:end_time))
  end

  def update_planning_date
    self.itil_changes.includes(:custom_field, :change_state, :itil_module_status, :requester).each do |change|
      change.update({planned_start_date: self.start_time.utc, planned_end_date: self.end_time.utc})
    end
  end

  def dissociate_changes
    if maintenance_window?
      self.itil_changes.includes(:custom_field, :change_state, :itil_module_status, :requester).each do |change|
        change.update(change_window_id: nil)
      end
    elsif cab_meeting?
      update_cab_reminders(self.change_event)
    end
  end

  def update_association_es?
    ::Change::Search::ChangeWindow.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= ::Change::Search::ChangeWindow.fetch_custom_write_params(self)
  end
end
