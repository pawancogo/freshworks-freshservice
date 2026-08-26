# frozen_string_literal: true

class UpdateCitadel < BaseWorker
  include Citadel::AccountHelper

  sidekiq_options queue: :citadel, retry: 3

  def perform(args)
    send(args[:action], args)
  rescue => e
    Rails.logger.error("Failed to #{args[:action]} citadel account for fs account : #{e.message} *** backtrace: #{e.backtrace}")
    raise e
  end
end
