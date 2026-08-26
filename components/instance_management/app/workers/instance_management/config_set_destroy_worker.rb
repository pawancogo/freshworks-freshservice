# frozen_string_literal: true
module InstanceManagement
  class ConfigSetDestroyWorker < BaseWorker
    include InstanceManagement:: Core:: Helpers:: StorageHelper

    sidekiq_options queue: :im_clear_data

    def perform(args)
      config_set = Account.current.config_sets.trashed.find_by(id: args[:config_set_id])
      return Rails.logger.info "Trashed config set #{args[:config_set_id]} not found in Account #{Account.current.id}" unless config_set

      config_set.config_set_items.in_batches { |batch| batch.delete_all; sleep(0.1) }
      delete_data_dump(config_set)
      config_set.delete
    end

    private

    def delete_data_dump(config_set)
      return unless config_set.import_set?

      cleanup_dump_files(config_set)
    end
  end
end
