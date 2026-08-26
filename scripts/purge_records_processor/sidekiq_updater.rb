# frozen_string_literal: true

module Scripts
  class PurgeRecordsProcessor
    module SidekiqUpdater
      SIDEKIQ_CONFIG_PATH = 'config/sidekiq_classification.yml'

      def update_sidekiq_classification(models)
        unless File.exist?(SIDEKIQ_CONFIG_PATH)
          @warnings << "Sidekiq classification file not found: #{SIDEKIQ_CONFIG_PATH}"
          return
        end

        sidekiq_config = YAML.load_file(SIDEKIQ_CONFIG_PATH)
        classification = sidekiq_config['classification'] || {}
        clear_account_data_queues = classification['clear_account_data'] || []

        queues_to_add = find_missing_queues(models, clear_account_data_queues)

        if queues_to_add.empty?
          puts '  ✓ All sidekiq queues already configured'
          return
        end

        add_queues_to_config(sidekiq_config, queues_to_add, clear_account_data_queues)
      end

      private

      def find_missing_queues(models, existing_queues)
        queues_to_add = []
        models.each do |model_key, model_config|
          queue = model_config['sidekiq_queue']
          next unless queue
          next if existing_queues.include?(queue)

          queues_to_add << queue
          puts "  → Adding queue '#{queue}' for model '#{model_key}'"
        end
        queues_to_add
      end

      def add_queues_to_config(sidekiq_config, queues_to_add, clear_account_data_queues)
        queues_to_add.each { |queue| clear_account_data_queues << queue }

        File.write(SIDEKIQ_CONFIG_PATH, YAML.dump(sidekiq_config))
        @changes_made = true
        puts "  ✓ Added #{queues_to_add.size} queue(s) to sidekiq_classification.yml"
      end
    end
  end
end
