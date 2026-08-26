# frozen_string_literal: true
module Ticket
  class MajorIncidentFixtureWorker < BaseWorker
    sidekiq_options queue: :signup, retry: 1

    def perform(_args)
      SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS, Workspace::MAJOR_INCIDENT_FIXTURE_PATH)

      # We invoke the ClosureRuleFixture & PostIncidentReportTemplateFixture to update the cache effectively.
      # Each workspace requires its Config committed individually, rather than waiting until the transaction's end.
      return if Current.workspace_creation_seeding.present?
      MajorIncident::MiDefaultClosureRuleFixtureService.call
      MajorIncident::PostIncidentReport::Template::FixtureService.call
      MajorIncident::PostIncidentReport::EmailNotification::FixtureService.call
    end
  end
end
