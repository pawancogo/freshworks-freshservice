# frozen_string_literal: true

MajorIncident::MajorIncidentFixtureService.call unless Account.current&.cloned_account?
