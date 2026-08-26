# frozen_string_literal: true

module Change
  class TimeEntriesController < Change::ApplicationController
    include Itil::TimeEntriesConcern
  end
end
