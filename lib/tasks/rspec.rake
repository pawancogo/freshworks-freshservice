if Rails.env.test?
  
  require './spec/freshdesk_spec'
  require './spec/freshservice_spec'

  SpecConfig = FreshserviceSpec.namespace_tasks
  DefaultTasks = FreshserviceSpec.tasks
  SelectedSpecTasks = if ENV['RSPEC_CONTAINER_MAP_PATH'].present? && File.exist?(ENV['RSPEC_CONTAINER_MAP_PATH'])
                        JSON.parse(File.read(ENV['RSPEC_CONTAINER_MAP_PATH']))
                      else
                        []
                      end

  rspec_gem_dir = nil
  Dir["#{Rails.root}/vendor/gems/*"].each do |subdir|
    rspec_gem_dir = subdir if subdir.gsub("#{Rails.root}/vendor/gems/","") =~ /^(\w+-)?rspec-(\d+)/ && File.exist?("#{subdir}/lib/spec/rake/spectask.rb")
  end
  rspec_plugin_dir = File.expand_path(File.dirname(__FILE__) + '/../../vendor/plugins/rspec')

  if rspec_gem_dir && (test ?d, rspec_plugin_dir)
    raise "\n#{'*'*50}\nYou have rspec installed in both vendor/gems and vendor/plugins\nPlease pick one and dispose of the other.\n#{'*'*50}\n\n"
  end

  if rspec_gem_dir
    $LOAD_PATH.unshift("#{rspec_gem_dir}/lib")
  elsif File.exist?(rspec_plugin_dir)
    $LOAD_PATH.unshift("#{rspec_plugin_dir}/lib")
  end

  # Don't load rspec if running "rake gems:*"
  unless ARGV.any? {|a| a =~ /^gems/}

    begin
      require 'spec/rake/spectask'
    rescue LoadError
      module Spec
        module Rake
          class SpecTask
            def initialize(name)
              task name do
                # if rspec-rails is a configured gem, this will output helpful material and exit ...
                require File.expand_path(File.join(File.dirname(__FILE__),"..","..","config","environment"))

                # ... otherwise, do this:
                raise <<-MSG
                #{"*" * 80}
                *  You are trying to run an rspec rake task defined in
                *  #{__FILE__},
                *  but rspec can not be found in vendor/gems, vendor/plugins or system gems.
                  #{"*" * 80}
                MSG
              end
            end
          end
        end
      end
    end
    rspec_plugin_dir = File.expand_path(File.dirname(__FILE__) + '/../../vendor/plugins/rspec')

    if rspec_gem_dir && (test ?d, rspec_plugin_dir)
      raise "\n#{'*'*50}\nYou have rspec installed in both vendor/gems and vendor/plugins\nPlease pick one and dispose of the other.\n#{'*'*50}\n\n"
    end

    if rspec_gem_dir
      $LOAD_PATH.unshift("#{rspec_gem_dir}/lib")
    elsif File.exist?(rspec_plugin_dir)
      $LOAD_PATH.unshift("#{rspec_plugin_dir}/lib")
    end

    def create_namespace_task(name_space, task_array)
      namespace name_space do
        task_array.each { |task|
          task.each { |key, val|
            create_task(key, val)
          }
        }
      end
    end

    def create_task(task_name, task_attributes)
      default_spec_opts = ['--require', 'spec_helper_selector', '--options', "\"#{Rails.root}/spec/spec.opts\""]
      desc task_attributes[:description] if task_attributes[:description]
      RSpec::Core::RakeTask.new(task_name) do |t|
        t.rspec_opts = task_attributes[:spec_opts] || default_spec_opts
        t.rspec_opts += ['--tag', 'type:request'] if task_name.to_s.include?("integration_spec_group")
        # Add --order random if RSPEC_RANDOMIZE environment variable is true
        if ENV['RSPEC_RANDOMIZE'] == 'true'
          t.rspec_opts += ['--order', 'random']
        end
        # Add --seed if RSPEC_SEED environment variable is set (for reproducible random order)
        if ENV['RSPEC_SEED'].present?
          t.rspec_opts += ['--seed', ENV['RSPEC_SEED']]
        end
        specs_array = task_attributes[:files] || task_attributes['specs']
        file_list = specs_array ? FileList.new(specs_array).uniq : FileList.new([])
        ENV['NO_PARALLEL'], ENV['CURRENT_NODE'] = 1, 0 unless ENV['NO_PARALLEL']
        exclude_list = task_attributes['exclude'] ? FileList.new(task_attributes['exclude']).uniq : []
        t.pattern = FileList.new(file_list.to_a.in_groups(ENV['NO_PARALLEL'].to_i, false)[ENV['CURRENT_NODE'].to_i]-exclude_list)
      end
    end

    # Create a parallel variant of a rake task using parallel_tests gem.
    # For each container task "foo", this creates "foo_parallel" which runs
    # specs via parallel_rspec instead of a single RSpec process.
    #
    # Composes with pod-level splitting: if NO_PARALLEL/CURRENT_NODE are set,
    # files are first split across pods (same in_groups logic as create_task),
    # then the pod's share is run with PARALLEL_COUNT parallel_tests workers.
    #
    # Usage: PARALLEL_COUNT=4 rake spec:container_name_parallel
    # With pod splitting: NO_PARALLEL=2 CURRENT_NODE=0 PARALLEL_COUNT=4 rake spec:container_name_parallel
    def create_parallel_task(task_name, task_attributes)
      parallel_task_name = "#{task_name}_parallel"
      desc "Run #{task_name} specs in parallel (PARALLEL_COUNT env var, default: #{task_attributes[:parallel_count] || 4})"

      task parallel_task_name do
        require 'parallel_tests'

        # Determine worker count: env var > task attribute > default 4
        parallel_count = (ENV['PARALLEL_COUNT'] || task_attributes[:parallel_count] || 4).to_i

        # Build file list and apply pod-level splitting (same logic as create_task)
        specs_array = task_attributes[:files] || task_attributes['specs']
        file_list = specs_array ? FileList.new(specs_array).uniq : FileList.new([])
        exclude_list = task_attributes['exclude'] ? FileList.new(task_attributes['exclude']).uniq : []

        # Apply pod-level file splitting via NO_PARALLEL/CURRENT_NODE
        # This is the same in_groups logic from create_task — ensures each pod gets its share
        ENV['NO_PARALLEL'], ENV['CURRENT_NODE'] = '1', '0' unless ENV['NO_PARALLEL']
        no_parallel = ENV['NO_PARALLEL'].to_i
        current_node = ENV['CURRENT_NODE'].to_i
        files = file_list.to_a.in_groups(no_parallel, false)[current_node] - exclude_list

        if files.nil? || files.empty?
          puts "No spec files found for #{task_name}_parallel (pod #{current_node}/#{no_parallel}), skipping."
          next
        end

        if files.size == 1
          # Single file: use parallel_split_test to split examples across workers.
          # parallel_tests distributes at the file level, so with 1 file only 1 worker
          # would do work. parallel_split_test splits *examples within* a single file
          # across N processes, using the same TEST_ENV_NUMBER convention for DB/Redis isolation.
          puts "Pod #{current_node}/#{no_parallel}: Single file detected — using parallel_split_test with #{parallel_count} workers on #{files.first}"

          split_report_prefix = File.join('reports', "split_#{task_name.to_s.gsub(/[^0-9A-Za-z_]/, '_')}_#{current_node}")
          FileUtils.rm_rf(split_report_prefix)

          cmd_parts = [
            'bundle', 'exec', 'parallel_split_test',
            files.first,
            '--require', 'parallel_report_helper',
            '--format', 'progress'
          ]
          # Integration specs need spec_helper_selector + type:request to load integration_spec_helper (make_account_current, etc.)
          if task_name.to_s.include?('integration_spec_group')
            cmd_parts += ['--require', 'spec_helper_selector', '--tag', 'type:request']
          end

          if ENV['RSPEC_RANDOMIZE'] == 'true'
            cmd_parts += ['--order', 'random']
          end

          # Keep split-test worker reports out of the shared reports/json directory
          # until the run completes. Otherwise a single-file split task can poison the
          # container-level merge with unrelated report.json/report2.json files.
          cmd = "PARALLEL_SPLIT_TEST_PROCESSES=#{parallel_count} RSPEC_SPLIT_REPORT_PREFIX=#{split_report_prefix} #{cmd_parts.join(' ')}"
          puts "Executing (single-file split): #{cmd}"

          success = system(cmd)
          split_exit_status = $?.exitstatus

          # Copy the isolated split-worker reports back into the canonical reports/
          # directories so the downstream merge/upload path stays unchanged.
          FileUtils.mkdir_p('reports/json')
          FileUtils.mkdir_p('reports/junit')
          FileUtils.cp_r(Dir[File.join(split_report_prefix, 'json', '*')], 'reports/json') if Dir.exist?(File.join(split_report_prefix, 'json'))
          FileUtils.cp_r(Dir[File.join(split_report_prefix, 'junit', '*')], 'reports/junit') if Dir.exist?(File.join(split_report_prefix, 'junit'))

          unless success
            abort "parallel_split_test failed for #{task_name}_parallel (exit code: #{split_exit_status})"
          end
        else
          # Multiple files: use parallel_tests to distribute files across workers
          puts "Pod #{current_node}/#{no_parallel}: Running #{files.size} spec files with #{parallel_count} parallel_tests workers..."

          # Build the parallel_rspec command
          # parallel_tests default: TEST_ENV_NUMBER="" for first worker, "2" for second — matches database.yml ERB
          cmd_parts = [
            'bundle', 'exec', 'parallel_rspec',
            '-n', parallel_count.to_s,
            '--verbose-process-command',
            '--prefix-output-with-test-env-number' # labels streamed chunks only; does not serialize stdout
          ]

          # Group-by strategy: use runtime-based grouping when an execution time report
          # is available (uploaded to S3 by prestaging pipeline), fall back to filesize.
          # The execution_time_report.json format is { "file_path": seconds } — we convert
          # it to parallel_tests runtime log format (file_path:seconds).
          group_by = 'filesize'
          runtime_log = ENV['PARALLEL_RUNTIME_LOG'] || 'tmp/parallel_runtime_rspec.log'
          execution_report_path = ENV['EXECUTION_TIME_REPORT'] || File.join(Rails.root, 'execution_time_report.json')

          if File.exist?(execution_report_path)
            begin
              report = JSON.parse(File.read(execution_report_path))
              FileUtils.mkdir_p(File.dirname(runtime_log))
              File.open(runtime_log, 'w') do |f|
                report.each { |file_path, seconds| f.puts "#{file_path}:#{seconds}" }
              end
              group_by = 'runtime'
              puts "Using runtime-based grouping (#{report.size} entries from #{File.basename(execution_report_path)})"
            rescue => e
              puts "Failed to parse #{File.basename(execution_report_path)}: #{e.message}, falling back to filesize"
            end
          else
            puts "No execution time report found at #{execution_report_path}, using filesize grouping"
          end

          cmd_parts += ['--group-by', group_by]
          cmd_parts += ['--runtime-log', runtime_log] if group_by == 'runtime'

          # Collect RSpec-specific options to pass after `--`
          rspec_options = []

          # Pass randomization if requested
          if ENV['RSPEC_RANDOMIZE'] == 'true'
            rspec_options += ['--order', 'random']
          end

          # Integration specs need spec_helper_selector + type:request to load integration_spec_helper (make_account_current, etc.)
          if task_name.to_s.include?('integration_spec_group')
            rspec_options += ['--require', 'spec_helper_selector', '--tag', 'type:request']
          end

          if rspec_options.any?
            cmd_parts += ['--']
            cmd_parts += rspec_options
          end

          cmd_parts += ['--']
          cmd_parts += files

          cmd = cmd_parts.join(' ')
          puts "Executing: #{cmd}"

          success = system(cmd)

          unless success
            abort "parallel_rspec failed for #{task_name}_parallel (exit code: #{$?.exitstatus})"
          end
        end
      end
    end

    # Create parallel namespace task for spec namespaces
    def create_parallel_namespace_task(name_space, task_array)
      namespace name_space do
        task_array.each { |task|
          task.each { |key, val|
            create_parallel_task(key, val)
          }
        }
      end
    end

    def create_selected_spec_task(task_name, files)
      task_name = "#{task_name}_predicted"
      RSpec::Core::RakeTask.new(task_name) do |t|
        t.rspec_opts = [
          '--require', 'spec_helper_selector',
          '--options', "\"#{Rails.root}/spec/spec.opts\""
        ]
        t.rspec_opts += ['--tag', 'type:request'] if task_name.to_s.include?("integration_spec_group")
        # Add --order random if RSPEC_RANDOMIZE environment variable is true
        if ENV['RSPEC_RANDOMIZE'] == 'true'
          t.rspec_opts += ['--order', 'random']
        end
        # Add --seed if RSPEC_SEED environment variable is set (for reproducible random order)
        if ENV['RSPEC_SEED'].present?
          t.rspec_opts += ['--seed', ENV['RSPEC_SEED']]
        end
        t.pattern = FileList.new(files)
      end
    end

    Rake.application.instance_variable_get('@tasks').delete_if { |key,val| key.to_s.match(/^(spec|default)/) }

    #spec_prereq = File.exist?(File.join(Rails.root, 'config', 'database.yml')) ? "db:test:prepare" : :noop
    spec_prereq = :noop
    task :noop do
    end

    task :default => :spec
    task :stats => "spec:statsetup"

    create_task({:spec => spec_prereq}, {:description => "Run all specs in spec directory (excluding plugin specs)", 
    :files => 'spec/**/*_spec.rb' } )

    namespace :spec do
      desc "Run all specs in spec directory with RCov (excluding plugin specs)"
      namespace :db do
        namespace :fixtures do
          desc "Load fixtures (from spec/fixtures) into the current environment's database.  Load specific fixtures using FIXTURES=x,y. Load from subdirectory in test/fixtures using FIXTURES_DIR=z."
          task :load => :environment do
            ActiveRecord::Base.establish_connection(Rails.env)
            base_dir = File.join(Rails.root, 'spec', 'fixtures')
            fixtures_dir = ENV['FIXTURES_DIR'] ? File.join(base_dir, ENV['FIXTURES_DIR']) : base_dir
            require 'active_record/fixtures'
            (ENV['FIXTURES'] ? ENV['FIXTURES'].split(/,/).map {|f| File.join(fixtures_dir, f) } : Dir.glob(File.join(fixtures_dir, '*.{yml,csv}'))).each do |fixture_file|
              Fixtures.create_fixtures(File.dirname(fixture_file), File.basename(fixture_file, '.*'))
            end
          end
        end
      end

      SpecConfig.each { |elem, val| create_namespace_task(elem, val[:tasks]) }
      DefaultTasks.each { |elem, val| create_task(elem, val) }
      SelectedSpecTasks.each { |elem, val| create_selected_spec_task(elem, val) }

      # Create parallel versions of all tasks (accessible as spec:container_name_parallel)
      SpecConfig.each { |elem, val| create_parallel_namespace_task(elem, val[:tasks]) }
      DefaultTasks.each { |elem, val| create_parallel_task(elem, val) }

      containers_file = ENV['RSPEC_CONTAINERS_CONFIG_PATH'].presence || File.join(Rails.root, 'spec', 'containers_with_specs.yml')
      if File.exist?(containers_file)
        require 'yaml'
        containers = YAML.load_file(containers_file)
        containers.each do |container_name, val|
          parallel_task_name = "#{container_name}_parallel"

          # Some container names, notably integration_spec_group, are already defined by the
          # default task config using glob patterns from containers_with_specs.yml.
          # When an active containers file is provided, it must win so runtime-expanded frozen
          # containers and auto-tracked subgroups are honored consistently.
          ['spec:' + container_name.to_s, 'spec:' + parallel_task_name].each do |task_key|
            if Rake::Task.task_defined?(task_key)
              Rake.application.instance_variable_get('@tasks').delete(task_key)
            end
          end

          create_task(container_name, val)
          create_parallel_task(container_name, val)
        end
      end

      RSpec::Core::RakeTask.new(:rcov) do |t|
        t.rspec_opts = ['--options', "\"#{Rails.root}/spec/spec.opts\""]
        t.pattern = FileList['spec/**/*_spec.rb']
        t.rcov = true
        t.rcov_opts = lambda do
          IO.readlines("#{Rails.root}/spec/rcov.opts").map {|l| l.chomp.split " "}.flatten
        end
        Rake::Task["db:schema:load".to_sym].invoke
        Rake::Task["db:create_reporting_tables".to_sym].invoke
        Rake::Task["db:create_trigger".to_sym].invoke
        Rake::Task["db:perform_table_partition".to_sym].invoke

        auto_increment_query = "ALTER TABLE shard_mappings AUTO_INCREMENT = #{Time.now.to_i}"
        ActiveRecord::Base.connection.execute(auto_increment_query)
      end
      
      desc "Print Specdoc for all specs (excluding plugin specs)"
      RSpec::Core::RakeTask.new(:doc) do |t|
        t.rspec_opts = ["--format", "specdoc", "--dry-run"]
        t.pattern = FileList['spec/**/*_spec.rb']
      end

      desc "Print Specdoc for all plugin examples"
      RSpec::Core::RakeTask.new(:plugin_doc) do |t|
        t.rspec_opts = ["--format", "specdoc", "--dry-run"]
        t.pattern = FileList['vendor/plugins/**/spec/**/*_spec.rb'].exclude('vendor/plugins/rspec/*')
      end

      desc "Run the code examples in vendor/plugins (except RSpec's own)"
      RSpec::Core::RakeTask.new(:plugins => spec_prereq) do |t|
        t.rspec_opts = ['--options', "\"#{Rails.root}/spec/spec.opts\""]
        t.pattern = FileList['vendor/plugins/**/spec/**/*_spec.rb'].exclude('vendor/plugins/rspec/*').exclude("vendor/plugins/rspec-rails/*")
      end

      namespace :plugins do
        desc "Runs the examples for rspec_on_rails"
        RSpec::Core::RakeTask.new(:rspec_on_rails) do |t|
          t.rspec_opts = ['--options', "\"#{Rails.root}/spec/spec.opts\""]
          t.pattern = FileList['vendor/plugins/rspec-rails/spec/**/*_spec.rb']
        end
      end

      # Setup specs for stats
      task :statsetup do
        require 'code_statistics'
        ::STATS_DIRECTORIES << %w(Model\ specs spec/models) if File.exist?('spec/models')
        ::STATS_DIRECTORIES << %w(View\ specs spec/views) if File.exist?('spec/views')
        ::STATS_DIRECTORIES << %w(Controller\ specs spec/controllers) if File.exist?('spec/controllers')
        ::STATS_DIRECTORIES << %w(Helper\ specs spec/helpers) if File.exist?('spec/helpers')
        ::STATS_DIRECTORIES << %w(Library\ specs spec/lib) if File.exist?('spec/lib')
        ::STATS_DIRECTORIES << %w(Routing\ specs spec/routing) if File.exist?('spec/routing')
        ::STATS_DIRECTORIES << %w(Integration\ specs spec/integration) if File.exist?('spec/integration')
        ::CodeStatistics::TEST_TYPES << "Model specs" if File.exist?('spec/models')
        ::CodeStatistics::TEST_TYPES << "View specs" if File.exist?('spec/views')
        ::CodeStatistics::TEST_TYPES << "Controller specs" if File.exist?('spec/controllers')
        ::CodeStatistics::TEST_TYPES << "Helper specs" if File.exist?('spec/helpers')
        ::CodeStatistics::TEST_TYPES << "Library specs" if File.exist?('spec/lib')
        ::CodeStatistics::TEST_TYPES << "Routing specs" if File.exist?('spec/routing')
        ::CodeStatistics::TEST_TYPES << "Integration specs" if File.exist?('spec/integration')
      end
    end
  end
end