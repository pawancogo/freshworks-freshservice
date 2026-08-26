# frozen_string_literal: true
module Itil::TaskChangeIntegrationMethods
  extend ActiveSupport::Concern

  APPS = {
    google_calendar: Itil::Integrations::GoogleCalendar,
    office365: Itil::Integrations::OfficeCalendar
  }

  attr_accessor :calendar_event_start, :calendar_event_end

  def validate_calendar_event_date?(installed_app)
    return true if cab_meeting_integration?

    @calendar_event_start, @calendar_event_end = WorkspaceStrategies::Helpers::MarketplaceApps.fetch('set_calendar_event_date', self, installed_app)
    return calendar_event_start && calendar_event_end && (installed_app.name == 'google_calendar' || entity_resolved_or_deleted? || calendar_event_end >= Time.zone.now)
  end

  private

  def execute_operation
    installed_apps_hash = Account.current.installed_apps_from_cache.symbolize_keys
    self.class::APPS.each do |k, v|
      yield(installed_apps_hash, k, v) if installed_apps_hash[k]
    end
  end

  def create_calendar_event
    execute_operation do |installed_apps_hash, k, v|
      v.new(self, installed_apps_hash[k]).create if cab_meeting_integration? || !completed?
    end
  end

  def update_calendar_event
    execute_operation do |installed_apps_hash, k, v|
      @app = v.new(self, installed_apps_hash[k])
      send('update_' + k.to_s)
    end
  end

  def delete_calendar_event
    execute_operation do |installed_apps_hash, k, v|
      @app = v.new(self, installed_apps_hash[k])
      delete_app_event
    end
  end

  def update_google_calendar
    resource = @app.resource
    if completed?
      delete_app_event
    elsif owner_id
      if resource
        @app.update
      elsif !completed?
        @app.create
      end
    end
  end

  def update_office365
    resource = @app.resource
    integration_options = {}
    if cab_meeting_integration?
      resource ? @app.update(integration_options) : @app.create
    else
      integration_options[:previous_owner_id] = if is_a?(Helpdesk::Ticket)
        model_changes[:responder_id]&.first || responder_id
      else
        model_changes[:owner_id]&.first || owner_id
      end

      if completed?
        integration_options[:dismiss_reminder] = true
        @app.update(integration_options) if resource
      else
        resource ? @app.update(integration_options) : @app.create
      end
    end
  end

  def delete_app_event
    @app.delete if @app.resource
    end

  def cab_meeting_integration?
    is_a?(Itil::ChangeWindow) && cab_meeting?
    end

  def entity_resolved_or_deleted?
    model_changes[:deleted]&.last.eql?(true) || (model_changes[:status] && self.class::RESOLVED_STATUSES.include?(status) && !self.class::RESOLVED_STATUSES.include?(model_changes[:status].first))
  end
end
