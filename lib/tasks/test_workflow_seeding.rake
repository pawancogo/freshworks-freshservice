# frozen_string_literal: true

require Rails.root.join('spec/support/automated_workflow_framework/workflow_scenarios_seeder')
namespace :workflows do
  desc "Test workflow seeding from scenario files"
  task test_seeding: :environment do
    puts "=" * 80
    puts "Testing Workflow Seeding from Scenarios"
    puts "=" * 80
    
    account = Account.first
    unless account
      puts "❌ No account found! Run db:bootstrap first."
      exit 1
    end
    
    account.make_current
    
    user = account.users.first
    unless user
      puts "❌ No user found! Run db:bootstrap first."
      exit 1
    end
    User.current = user
    
    workspace = account.workspaces.first
    unless workspace
      puts "❌ No workspace found! Run db:bootstrap first."
      exit 1
    end
    workspace.make_current
    puts "✓ User: #{user.email}"
    puts "✓ Workspace: #{workspace.name}"
    puts ""
    
    # Create Locations business object if it doesn't exist
    puts "📦 Setting up Business Objects..."
    locations_bo = account.business_objects.find_or_create_by!(title: 'Locations') do |bo|
      bo.description = "Test Business Object for Locations"
      bo.lego_entity_id = 100
      bo.workspace_id = workspace.display_id
      bo.last_updated_user_id = user.id
    end
    puts "   ✓ Locations business object ready (ID: #{locations_bo.id}, Entity ID: #{locations_bo.lego_entity_id})"
    puts ""
    
    puts "🧹 Cleaning up old test workflows..."
    cleanup_count = account.workflows.where(
      "name LIKE ? OR description LIKE ? OR name LIKE ?",
      "%[TEST]%",
      "%[SCENARIO_SEEDED]%",
      "%Priority%Escalation%"
    ).destroy_all.size
    puts "   Removed #{cleanup_count} old workflows"
    puts ""
    
    scenario_file = Rails.root.join('spec/fixtures/scenarios/workflow_combined.yml')
    unless File.exist?(scenario_file)
      puts "❌ Scenario file not found: #{scenario_file}"
      exit 1
    end
    
    puts "📂 Loading scenarios from: #{scenario_file}"
    scenarios = YAML.load_file(scenario_file)
    
    if scenarios.blank? || scenarios['workflows'].blank?
      puts "❌ No workflows found in scenario file"
      exit 1
    end
    
    enabled_workflows = scenarios['workflows'].select { |name, config| config['enabled'] == true }
    
    if enabled_workflows.empty?
      puts "⚠️  No enabled workflows found (add 'enabled: true' to workflow definitions)"
      exit 0
    end
    
    puts "✓ Found #{enabled_workflows.size} enabled workflow(s)"
    puts ""
    
    seeder = AutomatedWorkflowFramework::WorkflowScenariosSeeder.new(default_status: Workflow::STATES[:inactive])
    
    puts "🚀 Creating workflows..."
    puts ""
    
    seeder.seed_scenarios_from_file(scenario_file)
  end
  
  desc "Seed workflows from all scenario files"
  task seed_all: :environment do
    puts "=" * 80
    puts "Seeding All Workflow Scenarios"
    puts "=" * 80
    
    account = Account.find_by(subdomain: 'localhost')
    unless account
      puts "❌ Account 'localhost' not found! Run db:bootstrap first."
      exit 1
    end
    
    account.make_current
    
    user = account.users.first
    unless user
      puts "❌ No user found! Run db:bootstrap first."
      exit 1
    end
    User.current = user
    
    workspace = account.workspaces.first
    unless workspace
      puts "❌ No workspace found! Run db:bootstrap first."
      exit 1
    end
    workspace.make_current
    
    puts "✓ Account: #{account.name}"
    puts "✓ User: #{user.email}"
    puts "✓ Workspace: #{workspace.name}"
    puts ""
    
    # Create Locations business object if it doesn't exist
    puts "📦 Setting up Business Objects..."
    locations_bo = account.business_objects.find_or_create_by!(title: 'Locations') do |bo|
      bo.description = "Test Business Object for Locations"
      bo.lego_entity_id = 100
      bo.workspace_id = workspace.display_id
      bo.last_updated_user_id = user.id
    end
    puts "   ✓ Locations business object ready (ID: #{locations_bo.id}, Entity ID: #{locations_bo.lego_entity_id})"
    puts ""
    
    scenarios_dir = Rails.root.join('spec/fixtures/scenarios')
    unless Dir.exist?(scenarios_dir)
      puts "❌ Scenarios directory not found: #{scenarios_dir}"
      exit 1
    end
    
    scenario_files = Dir[scenarios_dir.join('*.yml')]
    
    if scenario_files.empty?
      puts "❌ No scenario files found in #{scenarios_dir}"
      exit 1
    end
    
    puts "📂 Found #{scenario_files.size} scenario file(s)"
    puts ""
    
    seeder = AutomatedWorkflowFramework::WorkflowScenariosSeeder.new(default_status: Workflow::STATES[:inactive], quiet: true)
    
    total_created = 0
    total_failed = 0
    
    scenario_files.each do |file|
      puts "Processing: #{File.basename(file)}"
      
      scenarios = YAML.load_file(file)
      next if scenarios.blank? || scenarios['workflows'].blank?
      
      enabled_workflows = scenarios['workflows'].select { |name, config| config['enabled'] == true }
      next if enabled_workflows.empty?
      
      results = seeder.seed_scenarios(scenarios)
      
      total_created += results[:created].size
      total_failed += results[:failed].size
      
      puts "  ✓ Created: #{results[:created].size}, Failed: #{results[:failed].size}"
    end
    
    puts ""
    puts "=" * 80
    puts "Summary"
    puts "=" * 80
    puts "✓ Total Created: #{total_created} workflow(s)"
    puts "✗ Total Failed: #{total_failed} workflow(s)"
    puts "=" * 80
  end
end
