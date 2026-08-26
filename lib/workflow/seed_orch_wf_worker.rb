# frozen_string_literal: true
class Workflow::SeedOrchWfWorker < BaseWorker
  include Workflow::SeedWfMethods

  sidekiq_options queue: :workflow, retry: 1

  def perform(args)
    seed_data(args)
  end
end
