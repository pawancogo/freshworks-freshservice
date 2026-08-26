# frozen_string_literal: true
unless Rails.env.production?
  module Fdadmin
    class InternalStagingBotsController < Fdadmin::DevopsMainController
      include InternalStagingBots::Helper
      def fs_db_migrate
        input_params = {
          versions: get_down_migrations,
          action: :fs_db_migrate,
          user_id: params[:payload][:user_id],
          stack: params[:payload][:stack],
          down_up_mig: params[:payload][:down_up_mig]
        }
        GlobalSidekiqWorker.enqueue(DbMigrationWorker, input_params)
        render '/json_response', status: :ok
      end
    end
  end
end
