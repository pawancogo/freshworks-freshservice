# frozen_string_literal: true
unless Rails.env.production?
  module DataPopulator
    class InitiatePopulator < BaseWorker
      sidekiq_options queue: :data_populator

      POPULATOR_BATCH_SIZE = 100.0

      def perform(args)
        args.deep_symbolize_keys!
        args.delete(:skip_shard)
        args[:accounts].split(',').each { |acc| process_account(acc, args) }
        # Push event to central to update the enqueued status
        push_populator_enqueue_count(args)
      end

      private

      def process_account(account_id, args)
        Sharding.select_shard_of(account_id) do
          Account.find(account_id).make_current
          enqueue_populator(args)
        end
      end

      def enqueue_populator(args)
        counter = (args[:count].to_i / POPULATOR_BATCH_SIZE).ceil
        batch_count = args[:count].to_i
        counter.times do
          count = [batch_count, 100].min
          batch_count -= count
          SidekiqWorker.enqueue(Kernel.const_get("DataPopulator::#{args[:data_model_name].camelcase}Populator"), args.merge({ batch_count: count }))
        end
      end

      def push_populator_enqueue_count(args)
        DataPopulator::JobStatusSyncService.new(args.merge({ status: 'enqueued' })).push_to_central
      end
    end
  end
end
