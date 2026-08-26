# frozen_string_literal: true
class BackToWork::DataSeedWorker < BaseWorker
  include BackToWork::HelperMethods

  sidekiq_options queue: :random_jobs, retry: 1

  def perform(args)
    seed_data(args)
  end
end
