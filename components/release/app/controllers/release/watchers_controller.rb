# frozen_string_literal: true
module Release
  class WatchersController < Release::ApplicationController
    include Itil::WatchersConcern

    def worker_enqueue_enabled
      @worker_enqueue_enabled ||= true
    end
  end
end
