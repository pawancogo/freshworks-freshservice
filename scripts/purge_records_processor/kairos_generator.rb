# frozen_string_literal: true

module Scripts
  class PurgeRecordsProcessor
    module KairosGenerator
      KAIROS_RAKE_PATH = 'lib/tasks/kairos_scheduler.rake'
      MIGRATIONS_DIR = 'db/migrate'
      SCHEMA_PATH = 'db/schema.rb'

      def generate_kairos_rake_tasks_and_migrations(models)
        unless File.exist?(KAIROS_RAKE_PATH)
          @warnings << "Kairos rake file not found: #{KAIROS_RAKE_PATH}"
          return
        end

        rake_content = File.read(KAIROS_RAKE_PATH)
        models.each { |model_key, model_config| process_model_for_kairos(model_key, model_config, rake_content) }
        finalize_kairos_generation
      end

      private

      def process_model_for_kairos(model_key, model_config, rake_content)
        task_name = "register_purge_#{model_key}"

        if rake_content.include?("task #{task_name}:")
          puts "  ✓ #{model_key}: rake task already exists"
          return
        end

        @new_models << model_key
        puts "  → #{model_key}: generating rake task and migration"

        append_rake_task(model_key, model_config)
        generate_migration(model_key)
      end

      def finalize_kairos_generation
        if @new_models.empty?
          puts '  ✓ All models already have Kairos rake tasks'
        else
          update_schema_version if @latest_migration_timestamp
          @changes_made = true
          puts "  ✓ Generated #{@new_models.size} rake task(s) and migration(s)"
        end
      end

      def append_rake_task(model_key, model_config)
        task_code = generate_rake_task_code(model_key, model_config)
        rake_content = File.read(KAIROS_RAKE_PATH)

        lines = rake_content.lines
        last_end_index = lines.rindex { |line| line.strip == 'end' }

        if last_end_index
          lines.insert(last_end_index, "\n#{task_code}\n")
          File.write(KAIROS_RAKE_PATH, lines.join)
        else
          @errors << "Could not find namespace end in #{KAIROS_RAKE_PATH}"
        end
      end

      def generate_rake_task_code(model_key, model_config)
        description = model_config['description'] || "Purge #{model_key} records"

        <<~RUBY.gsub(/^/, '  ')
          # Auto-generated task for purge job: #{model_key}
          # #{description}
          task register_purge_#{model_key}: :load_config do
            model_key = '#{model_key}'
            purge_config = YAML.safe_load_file(Rails.root.join('config', 'purge_records.yml'), aliases: true)
            model_config = purge_config.dig('models', model_key)

            unless model_config
              puts "Model '\#{model_key}' not found in purge_records.yml"
              next
            end

            cron_expression = model_config['cron']
            scheduled_time = calculate_next_cron_time(cron_expression)

            config[:cron] = cron_expression
            config[:job_id] = "FS_PURGE_\#{model_key.upcase}"
            config[:model] = model_key

            schedule_kairos_job(
              to_invoke: 'purge_records',
              scheduled_time: scheduled_time.iso8601,
              config: config
            )
          end
        RUBY
      end

      def generate_migration(model_key)
        sleep(1) if @latest_migration_timestamp
        timestamp = generate_migration_timestamp
        @latest_migration_timestamp = timestamp
        class_name = "RegisterKairosPurge#{camelize(model_key)}"
        filename = "#{MIGRATIONS_DIR}/#{timestamp}_register_kairos_purge_#{model_key}.rb"

        migration_content = build_migration_content(model_key, class_name)
        File.write(filename, migration_content)
        puts "    Created migration: #{filename}"
      end

      def build_migration_content(model_key, class_name)
        <<~RUBY
          # frozen_string_literal: true

          # Auto-generated migration to register Kairos purge job for #{model_key}
          # This migration runs once during deployment to register the scheduled job
          class #{class_name} < ActiveRecord::Migration[6.1]
            shard :none

            def up
              Rails.logger.info "Registering Kairos purge job for #{model_key}..."
              Rake::Task['kairos_schedules:register_purge_#{model_key}'].invoke
              Rails.logger.info "Successfully registered Kairos purge job for #{model_key}"
            rescue StandardError => e
              Rails.logger.warn "Failed to register Kairos job for #{model_key}: \#{e.message}"
              # Don't fail the migration - the job can be registered manually if needed
              # raise e
            end

            def down
              Rails.logger.info "Note: Kairos job for #{model_key} must be deleted manually if needed"
            end
          end
        RUBY
      end

      def generate_migration_timestamp
        Time.now.utc.strftime('%Y%m%d%H%M%S')
      end

      def camelize(string)
        string.split('_').map(&:capitalize).join
      end

      def update_schema_version
        unless File.exist?(SCHEMA_PATH)
          @warnings << "Schema file not found: #{SCHEMA_PATH}"
          return
        end

        schema_content = File.read(SCHEMA_PATH)
        schema_version = format_schema_version(@latest_migration_timestamp)

        updated_content = schema_content.gsub(
          /(ActiveRecord::Schema(?:\[\d+\.\d+\])?\.define\(version: )\d{4}_\d{2}_\d{2}_\d{6}(\))/,
          "\\1#{schema_version}\\2"
        )

        if updated_content != schema_content
          File.write(SCHEMA_PATH, updated_content)
          puts "  ✓ Updated schema.rb version to #{schema_version}"
        else
          @warnings << 'Could not update schema.rb version - pattern not found'
        end
      end

      def format_schema_version(timestamp)
        "#{timestamp[0..3]}_#{timestamp[4..5]}_#{timestamp[6..7]}_#{timestamp[8..13]}"
      end
    end
  end
end
