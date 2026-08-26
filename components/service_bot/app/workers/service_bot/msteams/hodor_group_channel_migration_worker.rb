# frozen_string_literal: true
module ServiceBot
  module Msteams
    class HodorGroupChannelMigrationWorker < BaseWorker
      sidekiq_options queue: :freshchannel_message

      def perform(args)
        ServiceBot::Msteams::HodorGroupChannelDataMigrator.new(args).call
      end
    end
  end
end
