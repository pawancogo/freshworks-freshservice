# frozen_string_literal: true

MajorIncident::MajorIncidentFixtureService.call unless Workspace.current.try(:cloned_workspace?)
