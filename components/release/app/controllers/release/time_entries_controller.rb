# frozen_string_literal: true

module Release
  class TimeEntriesController < Release::ApplicationController
    include Itil::TimeEntriesConcern
  end
end
