# frozen_string_literal: true

module Problem
  class TimeEntriesController < Problem::ApplicationController
    include Itil::TimeEntriesConcern
  end
end
