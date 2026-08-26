# frozen_string_literal: true
module Change
  class WatchersController < Change::ApplicationController
    include Itil::WatchersConcern

    def worker_enqueue_enabled
      @worker_enqueue_enabled ||= true
    end
  end
end
