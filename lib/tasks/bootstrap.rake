# frozen_string_literal: true
require "#{Rails.root}/lib/env_helper"
if EnvHelper.mock_formserv?
  require 'webmock'
  include WebMock::API
  require "#{Pathname.pwd}/spec/support/fake_formserv.rb"
end

namespace :db do
  desc 'Load an initial set of data'
  task :bootstrap => :environment do
    abort('DB contains more than 5 accounts : check DB endpoint') if ActiveRecord::Base.connection.table_exists?('accounts') && Account.count > 5
    unless Rails.env.production?
      if Rails.env.test?
        fixtures_dir = Rails.root.join('spec/fixtures/files')
        stale_count = `find #{fixtures_dir} -name 'temp_*.json' | wc -l`.to_i
        if stale_count > 0
          puts "Cleaning #{stale_count} stale temp_* fixture(s) before db:bootstrap..."
          system("find #{fixtures_dir} -name 'temp_*.json' -delete")
        else
          puts "No stale temp_* fixtures found before db:bootstrap."
        end
      end

      if EnvHelper.mock_formserv?
        puts "Mocking Formserv Server"
        WebMock.enable!
        WebMock.allow_net_connect!
        WebMock.stub_request(:any, /formserv-staging.freshworksapi.com/).to_rack(FakeFormserv)
      end
      puts 'Creating tables...'
      ENV["DISABLE_DATABASE_ENVIRONMENT_CHECK"] = "1"

      if Rails.env.test?
        # schema.rb uses 128 partitions; use 1 in test for a smaller DB.
        schema_path = Rails.root.join("db/schema.rb")
        content = File.read(schema_path).gsub(/PARTITIONS\s+\d+/, "PARTITIONS 1")
        Tempfile.create(["schema", ".rb"], Dir.tmpdir) do |f|
          f.write(content)
          f.flush
          load f.path
        end
        puts "Schema loaded (1 partition per table for test)."
      else
        Rake::Task["db:schema:load"].invoke
      end
      # ticket_stats_* are heavy; skip in test.
      if Rails.env.test?
        puts "Skipping reporting tables."
      else
        Rake::Task["db:create_reporting_tables"].invoke
      end

      Rake::Task["db:create_trigger"].invoke
      Rake::Task["db:perform_table_partition"].invoke

      puts 'Loading data...'
      ENV["FIXTURE_PATH"] = "db/fixtures/global"
      Rake::Task["db:seed_fu"].invoke

      puts "Populating the default record for global_blacklisted_ips table"
      PopulateGlobalBlacklistIpsTable.create_default_record

      if Rails.env.test?
        puts "Setting up Test Workflows"
        require Rails.root.join('spec/support/automated_workflow_framework/workflow_scenarios_seeder')
        
        account = Account.first
        account.make_current
        user = account.users.first
        User.current = user
        workspace = account.workspaces.first
        workspace.make_current
        account.workflows.where("name LIKE ?", "%[TEST]%").destroy_all
        puts "Removed old workflows"
        
        scenario_file = Rails.root.join('spec/fixtures/scenarios/workflow_combined.yml')
        if File.exist?(scenario_file)
          scenarios = YAML.load_file(scenario_file)
          
          if scenarios.present? && scenarios['workflows'].present?
            enabled_workflows = scenarios['workflows'].select { |name, config| config['enabled'] == true }
            
            if enabled_workflows.any?
              seeder = AutomatedWorkflowFramework::WorkflowScenariosSeeder.new(default_status: Workflow::STATES[:inactive])
              seeder.seed_scenarios_from_file(scenario_file)
            else
              puts "No enabled workflows found (add 'enabled: true' to workflow definitions"
            end
          end
        else
          puts "Scenario file not found: #{scenario_file}"
        end
        puts "All done!  You can now login to the test account at the localhost domain with the login #{Helpdesk::EMAIL[:sample_email]} and password test1234."
      elsif ENV["ACTIVATION_URL"]
        puts "Your test account is ready and you can set password and activate the same using this #{ENV["ACTIVATION_URL"]} \n\n"
      else
        puts 'Something went wrong, Please try again!!'
      end
    end
  end

  task :create_reporting_tables => :environment do
    puts 'Creating reporting tables...'
    Reports::CreateReportingMonthlyTables.create_tables
  end

  task :create_trigger => :environment do
    puts 'Creating database trigger for tickets display id...'
    ActiveRecord::Base.connection.execute(TriggerSql.sql_for_populating_ticket_display_id)
    puts 'Creating database trigger for ticket_statuses status id...'
    ActiveRecord::Base.connection.execute(TriggerSql.sql_for_populating_custom_status_id)
    puts 'Creating database trigger for itil_problems status id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_problem_display_id)
    puts 'Creating database trigger for itil_changes status id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_change_display_id)
    puts 'Creating database trigger for itil_releases status id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_release_display_id)
    puts 'Creating database trigger for cmdb ref id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_cmdb_ci_type_ref_id)
    puts 'Creating database trigger for itil tasks display id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_task_display_id)
    puts 'Creating database trigger for config_items display id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_ci_display_id)
    puts 'Creating database trigger for itil_statuses status id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_itil_status_id)
    puts 'Creating database trigger for cmdb_ci_type_field_values state id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_cmdb_ci_type_field_values_state_id)
    puts 'Creating database trigger for catalog_items display id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_catalog_item_display_id)
    puts 'Creating database trigger for cmdb_contracts display id...'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_cmdb_contract_display_id)
    puts 'Creating database trigger for cmdb_contract_types contract_type_id'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_cmdb_contract_types_contract_type_id)
    puts 'Creating database trigger for projects display id'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_project_display_id)
    puts 'Creating database trigger for onboarding requests display id'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_onboarding_requests_display_id)
    puts 'Creating database trigger for offboarding requests display id'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_offboarding_requests_display_id)
    puts 'Creating database trigger for entities display id'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_entities_display_id)
    puts 'Creating database trigger for Itil field choices - Choice id'
    ActiveRecord::Base.connection.execute(Itil::TriggerSql.sql_for_populating_itil_choice_id)
    puts 'Creating database trigger for workspaces display id...'
    ActiveRecord::Base.connection.execute(TriggerSql.sql_for_populating_workspace_display_id)
  end

  task :perform_table_partition => :environment do
    # check if we need to do this
    # as-is, our reference columns aren't unsigned
    # having IDs are unsigned doesn't really add any values in that case
    puts 'Adding auto increment to id columns'
    PerformTablePartition.add_auto_increment
    PerformItilPartition.add_auto_increment
  end
end
