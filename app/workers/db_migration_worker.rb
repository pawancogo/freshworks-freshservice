# frozen_string_literal: true
unless Rails.env.production?
  class DbMigrationWorker < BaseWorker
    include InternalStagingBots::Helper
    sidekiq_options queue: :internal_staging_bots, retry: 2

    PLANS_LIST = [:starter, :growth, :pro, :enterprise].freeze
    def perform(args)
      begin
        @args = args.symbolize_keys!
        safe_send(@args[:action])
      rescue => e
        Rails.logger.error "Exeption occured during db migrate - #{e.message}"
      ensure
        File.delete(@args[:full_file_path]) unless @args[:full_file_path].nil?
      end
    end

    def fs_flag_sync
      Rails.logger.info "inside - fs_flag_sync - args - #{@args.inspect}"
      up_flags = []
      errored_flags = []
      Erm::Store.cleanup(Erm::Base::NEW_SIGNUPS) # cleanup ERM flag from the Store if the flag cleanup was done
      @args[:erm_flags].each do |flag|
        begin
          Erm.enable({ feature: flag, level: 'new_signups' })
          Erm.enable({ feature: flag, level: 'plan', plans: PLANS_LIST })
          up_flags.push(flag)
        rescue => e
          Rails.logger.error("Exception in enabling flags or features #{flag}: #{e.message}")
          errored_flags.push(flag)
        end
      end
      @args[:up_flags] = up_flags
      @args[:errored_flags] = errored_flags
      Fdadmin::ApiCallsToInternalTools.make_api_request_to_internal_tools(:post, @args , :send_flag_sync_report, API_CONFIG_TOOLS[:freshops_url])
    end

    def fs_db_migrate
      Rails.logger.info "inside - fs_db_migrate - args - #{@args.inspect}"
      unless @args[:versions].empty?
        db_migration_reverse_sync
        set_latest_migration
      end
      Rails.logger.info "inside - end of fs_db_migrate - @args - #{@args.inspect}"
      Fdadmin::ApiCallsToInternalTools.make_api_request_to_internal_tools(:post, @args , :send_migration_job_details, API_CONFIG_TOOLS[:freshops_url])
    end

    def db_migration_reverse_sync
      Rails.logger.info "inside - db_migration_reverse_sync - args - #{@args.inspect}"
      @args[:file_path] = '/tmp/internal-slack-bot/db-migration'
      @args[:file_name] = "#{@args[:stack]}.txt"
      @args[:versions].each do |version|
        version = version.to_i
        migration_file = Dir["#{Rails.root}/db/migrate/#{version}*.rb"].first
        Rails.logger.info "migration_file - #{migration_file}"
        next if migration_file.nil?
        down_migration(migration_file, version) if @args[:down_up_mig].eql?('true')
        up_migration(migration_file, version)
      end
      Rails.logger.info "end of - db_migration_reverse_sync - args - #{@args.inspect}"
    end

    def set_latest_migration
      Rails.logger.info 'inside set_latest_migration'
      @args[:down_migrations] = get_down_migrations
      @args[:up_migrations] = @args[:versions] - @args[:down_migrations]
      Rails.logger.info "end of set_latest_migration @args - #{@args.inspect}"
    end

    def up_migration(migration_file, version)
      Rails.logger.info "inside - up_migration - args - #{version}"
      begin
        klass = get_migration_klass(migration_file, version)
        klass.up
        add_migration(version)
      rescue => e
        error_message = "An error occurred while running up migration for the version: #{version} - #{e.message}"
        Rails.logger.error(error_message)
        @args[:full_file_path] = save_error(@args[:file_path], @args[:file_name], error_message)
      end
    end

    def get_migration_klass(migration_file, version)
      require(migration_file)
      klass_name = File.basename(migration_file, '.rb').split("#{version}").last.tr('_', ' ').split.map(&:capitalize).join
      klass_name.constantize.new
    end

    def down_migration(migration_file, version)
      Rails.logger.info "inside - down_migration - args - #{version}"
      begin
        klass = get_migration_klass(migration_file, version)
        klass.down
        remove_migration(version)
      rescue => e
        error_message = "An error occurred while running down migration for the version #{version} - #{e.message}"
        Rails.logger.error(error_message)
        @args[:full_file_path] = save_error(@args[:file_path], @args[:file_name], error_message)
      end
    end

    def add_migration(schema_version)
      Rails.logger.info "inside - add_migration - args - #{schema_version}"
      Sharding.run_on_all_shards do
        ActiveRecord::Base.connection.execute("insert ignore into schema_migrations values (#{schema_version})")
      end
    end

    def remove_migration(schema_version)
      Sharding.run_on_all_shards do
        ActiveRecord::Base.connection.execute("delete from schema_migrations where version = #{schema_version}")
      end
    end

    def save_error(file_path, file_name, error_message)
      Rails.logger.info "inside - save_error - args - #{file_path}"
      FileUtils.mkdir_p(file_path)
      full_file_path = File.join(file_path, file_name)
      File.open(full_file_path, 'a') do |file|
        file.puts(error_message)
        file.puts('=' * 50)
      end
      Rails.logger.info "full_path - #{full_file_path}"
      s3_path = 'db_migration_errors/' + file_name
      CloudAdapter::Storage.store(s3_path, File.open(full_file_path), S3_CONFIG[:temp_bucket])
      full_file_path
    end
  end
end
