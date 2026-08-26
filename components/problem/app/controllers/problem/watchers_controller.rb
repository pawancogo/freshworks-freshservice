# frozen_string_literal: true
module Problem
  class WatchersController < Problem::ApplicationController
    include Itil::WatchersConcern
  end
end
