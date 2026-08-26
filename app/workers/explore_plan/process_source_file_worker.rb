# frozen_string_literal: true

class ExplorePlan::ProcessSourceFileWorker < BaseWorker
  sidekiq_options queue: :explore_plan

  def perform(_args)
    ExplorePlan.process_source_file
  end
end
