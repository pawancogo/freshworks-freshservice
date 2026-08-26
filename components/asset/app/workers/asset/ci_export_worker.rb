# frozen_string_literal: true
module Asset
  class CiExportWorker < Export::Base
    sidekiq_options restart_limit: 3 # To-do: Need to remove this once Sidekiq-Pro is updated to version 5.2

    def perform(export_params)
      Asset::CiExporter.new(export_params).export
    end

    def terminate_job(args = [{}])
      Account.current.data_exports.find_by(id: args.first[:export_id].to_i)&.terminated!('Restart exceeded limit')
      super(args)
    end
  end
end
