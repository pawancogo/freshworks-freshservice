# frozen_string_literal: true

module SkillCore
  class SkillDestroyWorker < BaseWorker
    sidekiq_options queue: :route_iq, retry: 1

    def perform(args)
      SkillCore::Skills::SkillDestroy.call
    rescue => e
      Rails.logger.error("SkillDestroyWorker failed for args: #{args}, account: #{Account.current.id}, error: #{e.message}")
      raise e
    end
  end
end
