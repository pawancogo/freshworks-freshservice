# frozen_string_literal: true

module PreBootstrapMigrations
  def self.run_all
    begin
      Rails.logger.info("Starting pre-bootstrap migrations...")
      Erm::Store.send(:invalidate_cache)
      Erm.enable({level: 'new_signups', feature: :service_catalog})

      config_path = Rails.root.join('config/pre_bootstrap_migrations.yml')
      return unless File.exist?(config_path)

      config = YAML.load_file(config_path)
      migrations = config['pre_bootstrap_migrations'] || []

      migrations.each do |migration_file|
        next unless migration_file.is_a?(String)

        # Derive class name from filename using Rails conventions
        # e.g., "20250805095428_add_service_catalog_to_erm_cache.rb" -> "AddServiceCatalogToErmCache"
        migration_name = derive_class_name(migration_file)
        next unless migration_name

        # Run the migration
        Rails.logger.info("Running pre-bootstrap migration: #{migration_name}")
        run_specific_migration(migration_file, migration_name)
        Rails.logger.info("Invalidating erm cache after migration")
        Erm::Store.send(:invalidate_cache)
        Rails.logger.info("Enabled service catalog for MSP new signups? - #{Erm::Store.enabled_for?('msp_new_signups', 'service_catalog')}")
      end

      Rails.logger.info("Completed pre-bootstrap migrations")
    rescue => e
      Rails.logger.error("Error running pre-bootstrap migrations: #{e.message}")
      Rails.logger.error(e.backtrace.join("\n"))
      # Don't fail the bootstrap process, but log the error
      Rails.logger&.error("Pre-bootstrap migration failed: #{e.message}")
    end
  end

  def self.derive_class_name(migration_file)
    # Remove timestamp prefix, .rb extension, and convert to CamelCase
    # e.g., "20250805095428_add_service_catalog_to_erm_cache.rb" -> "AddServiceCatalogToErmCache"
    basename = File.basename(migration_file, '.rb')
    name_part = basename.sub(/^\d+_/, '') # Remove timestamp prefix
    name_part.camelize
  rescue => e
    Rails.logger.error("Could not derive class name from #{migration_file}: #{e.message}")
    nil
  end

  def self.migration_already_run?(migration_file)
    # Extract version from migration file name (YYYYMMDDHHMMSS format)
    version = migration_file&.match(/^(\d+)_/)&.[](1)
    return false unless version

    # Check if this version exists in schema_migrations table
    ActiveRecord::Base.connection.execute(
      "SELECT 1 FROM schema_migrations WHERE version = '#{version}'"
    ).any?
  rescue => e
    Rails.logger.error("Could not check migration status for #{migration_file}: #{e.message}")
    false
  end

  def self.run_specific_migration(migration_file, migration_name)
    # Find the migration class
    migration_path = Rails.root.join('db', 'migrate', migration_file)
    return unless File.exist?(migration_path)

    # Load the migration file
    load migration_path

    # Get the migration class and run the up method with safe navigation
    migration_class = migration_name&.constantize
    migration_class&.up

    # Mark as run in schema_migrations if it has a version
    version = migration_file&.match(/^(\d+)_/)&.[](1)
    if version
      ActiveRecord::Base.connection.execute(
        "INSERT IGNORE INTO schema_migrations (version) VALUES ('#{version}')"
      )
    end

    Rails.logger.info("Successfully executed pre-bootstrap migration: #{migration_name}")
  rescue => e
    Rails.logger.error("Failed to run migration #{migration_name}: #{e.message}")
    raise e
  end
end
