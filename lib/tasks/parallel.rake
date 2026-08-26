# frozen_string_literal: true

# Parallel test database management tasks
#
# These tasks manage multiple test databases for parallel_tests gem.
# parallel_tests runs N worker processes, each with its own database:
#   Worker 0 (primary): itildesk_test        (TEST_ENV_NUMBER="")
#   Worker 1:           itildesk_test2       (TEST_ENV_NUMBER="2")
#   Worker 2:           itildesk_test3       (TEST_ENV_NUMBER="3")
#   ...
#
# Usage:
#   RAILS_ENV=test bundle exec rake parallel:bootstrap[4]
#   RAILS_ENV=test bundle exec rake parallel:drop[4]

namespace :parallel do
  desc "Create and bootstrap all parallel test databases via mysqldump cloning"
  task :bootstrap, [:count] => :environment do |_t, args|
    count = (args[:count] || ENV['PARALLEL_TEST_WORKERS'] || 4).to_i
    snapshot_mode = ActiveRecord::Type::Boolean.new.cast(ENV['ENABLE_CI_BOOTSTRAP_SNAPSHOT'])

    if snapshot_mode
      puts "Phase 1/2: Skipping primary db:bootstrap (ENABLE_CI_BOOTSTRAP_SNAPSHOT=true)"
    else
      puts "Phase 1/2: Bootstrapping primary test databases (db:bootstrap)..."

      puts "  -> Clearing Memcached and Redis caches to prevent stale state errors..."
      system('nc localhost 11211 <<< "flush_all" || true')
      system('redis-cli FLUSHALL || true')

      puts "  -> Setting RAILS_ASSET_BUILD=true to prevent Authlogic::ModelSetupError..."
      ENV['RAILS_ASSET_BUILD'] = 'true'

      Rake::Task['db:bootstrap'].reenable
      Rake::Task['db:bootstrap'].invoke
    end

    if count < 2
      puts "parallel:bootstrap requires at least 2 workers (got #{count}). Skipping."
      next
    end

    # Read MySQL connection details from Rails database config (same source as db:bootstrap)
    db_config = ActiveRecord::Base.connection_db_config.configuration_hash
    mysql_user = ENV['MYSQL_USER'] || db_config[:username] || 'root'
    mysql_host = ENV['MYSQL_HOST'] || db_config[:host].presence
    mysql_password = ENV['MYSQL_PASSWORD'] || db_config[:password].presence
    mysql_auth = "-u #{mysql_user}"
    mysql_auth += " -h #{mysql_host}" if mysql_host.present?
    mysql_auth += " -p#{mysql_password}" if mysql_password.present?

    # The primary database (TEST_ENV_NUMBER="") is bootstrapped above via db:bootstrap.
    # We clone it to the parallel worker databases using mysqldump.
    primary_databases = {
      "itildesk_test" => "itildesk_test"
    }

    skip_sandbox = ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_SANDBOX_DB'])
    if skip_sandbox
      puts "  -> Skipping itildesk_sandbox_test database cloning (SKIP_SANDBOX_DB=true)"
    else
      primary_databases["itildesk_sandbox_test"] = "itildesk_sandbox_test"
    end

    puts "Phase 2/2: Cloning primary databases for #{count} parallel workers (mysql_host: #{mysql_host || 'localhost'})..."
    start_time = Time.now

    # Dump primary databases once
    dump_files = {}
    primary_databases.each do |source_db, _|
      dump_file = Rails.root.join("tmp", "#{source_db}_dump.sql").to_s
      puts "  Dumping #{source_db} to #{dump_file}..."
      dump_start = Time.now
      dump_cmd = "mysqldump #{mysql_auth} --single-transaction --quick --skip-add-locks --net_buffer_length=16M --routines --triggers --events #{source_db} > #{dump_file}"
      abort "Failed to dump #{source_db}" unless system(dump_cmd)
      dump_elapsed = (Time.now - dump_start).round(1)
      puts "  Dumped #{source_db} in #{dump_elapsed}s"
      dump_files[source_db] = dump_file
    end

    # Capture original settings
    original_sync_binlog = `mysql #{mysql_auth} -N -B -e "SELECT @@GLOBAL.sync_binlog"`.strip
    original_flush_log = `mysql #{mysql_auth} -N -B -e "SELECT @@GLOBAL.innodb_flush_log_at_trx_commit"`.strip

    begin
      # Temporarily disable strict disk syncing for massive I/O speedup
      system("mysql #{mysql_auth} -e 'SET GLOBAL sync_binlog = 0; SET GLOBAL innodb_flush_log_at_trx_commit = 2;'")

      # Phase 1: Clone all databases and copy fixture files in fully parallel flat threads.
      # Each thread handles one independent operation — no sequential waits within workers.
      # With 4 workers and 2 databases: 6 DB clone threads + 1 file copy thread = 7 threads.
      setup_sql = Rails.root.join("setup_3_2.sql").to_s
      has_setup_sql = File.exist?(setup_sql)
      fixtures_dir = Rails.root.join('spec/fixtures/files')

      # Find all temp_* prefixes dynamically
      temp_prefixes = Dir.glob(fixtures_dir.join('temp_*_*.json')).map do |file|
        File.basename(file).match(/^(temp_[^_]+)_/)[1]
      end.compact.uniq

      puts "  No temp_* fixture files found to clone (run with CI=true to mock Formserv)." if temp_prefixes.empty?

      db_threads = []
      (2..count).each do |worker_num|
        primary_databases.each do |source_db, _|
          db_threads << Thread.new(worker_num, source_db) do |wn, sdb|
            target_db = "#{sdb}#{wn}"
            dump_file = dump_files[sdb]
            puts "  [Worker #{wn}] Importing #{sdb} -> #{target_db}..."

            unless system("mysql #{mysql_auth} -e 'CREATE DATABASE IF NOT EXISTS `#{target_db}` CHARACTER SET utf8mb4'")
              Thread.current[:error] = "Failed to create database #{target_db}"
              next
            end

            import_start = Time.now
            # Optimize the import stream by disabling autocommit and constraint checks
            import_cmd = %Q{
              (echo "SET SESSION sql_log_bin=0; SET SESSION autocommit=0; SET SESSION foreign_key_checks=0; SET SESSION unique_checks=0;" && \
               cat #{dump_file} && \
               echo "COMMIT;") | mysql #{mysql_auth} --max_allowed_packet=512M #{target_db}
            }

            if system(import_cmd)
              import_elapsed = (Time.now - import_start).round(1)
              puts "  [Worker #{wn}] Imported #{sdb} -> #{target_db} in #{import_elapsed}s"
            else
              Thread.current[:error] = "Failed to clone #{sdb} -> #{target_db}"
            end
          end
        end
      end

      file_thread = nil
      if temp_prefixes.any?
        file_thread = Thread.new do
          (2..count).each do |worker_num|
            temp_prefixes.each do |prefix|
              files = Dir.glob(fixtures_dir.join("#{prefix}_*.json"))
              if files.any?
                puts "  [Worker #{worker_num}] Cloning #{files.size} #{prefix} fixture(s)..."
                files.each do |source_file|
                  basename = File.basename(source_file)
                  target_name = basename.sub("#{prefix}_", "#{prefix}#{worker_num}_")
                  FileUtils.cp(source_file, fixtures_dir.join(target_name))
                end
              end
            end
          end
        end
      end

      # Wait for all phase 1 threads (DB clones + file copies)
      threads_to_join = db_threads
      threads_to_join << file_thread if file_thread
      threads_to_join.each(&:join)

    ensure
      # Guarantee settings are restored, even if user hits Ctrl+C or script crashes
      system("mysql #{mysql_auth} -e 'SET GLOBAL sync_binlog = #{original_sync_binlog}; SET GLOBAL innodb_flush_log_at_trx_commit = #{original_flush_log};'")
    end

    # Cleanup temporary dump files
    dump_files.values.each do |file|
      File.delete(file) if File.exist?(file)
    end

    errors = db_threads.map { |t| t[:error] }.compact
    abort "parallel:bootstrap failed:\n  #{errors.join("\n  ")}" if errors.any?

    elapsed = (Time.now - start_time).round(1)
    puts "parallel:bootstrap completed in #{elapsed}s (#{count} workers, #{primary_databases.size} databases each)"
  end

  desc "Drop all parallel test databases"
  task :drop, [:count] => :environment do |_t, args|
    count = (args[:count] || ENV['PARALLEL_TEST_WORKERS'] || 4).to_i

    db_config = ActiveRecord::Base.connection_db_config.configuration_hash
    mysql_user = ENV['MYSQL_USER'] || db_config[:username] || 'root'
    mysql_host = ENV['MYSQL_HOST'] || db_config[:host].presence
    mysql_password = ENV['MYSQL_PASSWORD'] || db_config[:password].presence
    mysql_auth = "-u #{mysql_user}"
    mysql_auth += " -h #{mysql_host}" if mysql_host.present?
    mysql_auth += " -p#{mysql_password}" if mysql_password.present?

    puts "Dropping parallel test databases..."

    skip_sandbox = ActiveRecord::Type::Boolean.new.cast(ENV['SKIP_SANDBOX_DB'])

    (2..count).each do |worker_num|
      dbs_to_drop = ["itildesk_test#{worker_num}"]
      dbs_to_drop << "itildesk_sandbox_test#{worker_num}" unless skip_sandbox

      dbs_to_drop.each do |db_name|
        puts "  Dropping #{db_name}..."
        system("mysql #{mysql_auth} -e 'DROP DATABASE IF EXISTS `#{db_name}`'")
      end
    end

    puts "parallel:drop completed."
  end

  desc "Run all specs locally with parallel_tests"
  task :spec, [:count] do |_t, args|
    require 'etc'
    count = args[:count] || ENV['PARALLEL_TEST_WORKERS'] || [Etc.nprocessors, 4].min
    exec("bundle exec parallel_rspec -n #{count} spec/")
  end
end
