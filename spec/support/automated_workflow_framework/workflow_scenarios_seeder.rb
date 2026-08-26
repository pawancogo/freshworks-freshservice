# frozen_string_literal: true
require Rails.root.join('spec/support/workflows_helper.rb')
require_relative 'workflow_configuration_builder'

module AutomatedWorkflowFramework
  class WorkflowScenariosSeeder
    include WorkflowsHelper
    attr_reader :scenarios_path, :created_workflows, :total_created

    def initialize(default_status: Workflow::STATES[:inactive], quiet: false)
      @scenarios_path = Rails.root.join('db/fixtures/workflow_scenarios')
      @created_workflows = {}
      @total_created = 0
      @default_status = default_status
      @quiet = quiet
      @account = Account.current
      @workspace = Workspace.current
    end

    def seed_all_scenarios!
      scenario_files = Dir.glob("#{@scenarios_path}/*.yml")
      scenario_files.each do |scenario_file|
        category_name = File.basename(scenario_file, '.yml')
        Rails.logger.info "Processing #{category_name} scenarios..."

        workflows = seed_scenario_file(scenario_file)
        @created_workflows[category_name] = workflows
        @total_created += workflows.size
        Rails.logger.info "Created #{workflows.size} workflows"
      end
      @created_workflows
    end

    def seed_scenarios_from_file(file_path)
      Rails.logger.info "Testing single scenario: #{file_path}"
      result = { success: 0, failed: 0 }

      begin
        scenario_data = YAML.load_file(file_path)
        if scenario_data.key?('workflows')
          scenario_data['workflows'].each do |scenario_name, scenario_config|
            next unless scenario_config['enabled']

            workflow = create_workflow_from_scenario(scenario_name, scenario_config)
            if workflow
              result[:success] += 1
            else
              result[:failed] += 1
            end
          end
        end
      rescue => e
        result[:failed] += 1
        Rails.logger.error "Error: #{e.message}"
        raise scenario_data
      end
      result
    end

    private

    def seed_scenario_file(scenario_file)
      workflows = []

      begin
        scenario_data = YAML.load_file(scenario_file)
        scenario_data['workflows'].each do |scenario_name, scenario_config|
          next unless scenario_config['enabled']

          workflow = create_workflow_from_scenario(scenario_name, scenario_config)
          workflows << workflow if workflow
        end

      rescue => e
        Rails.logger.error "Failed to process scenario file #{scenario_file}: #{e.message}"
      end
      workflows
    end

    def create_workflow_from_scenario(scenario_name, scenario_config)
      begin
        symbolized_config = scenario_config.symbolize_keys
        builder = AutomatedWorkflowFramework::WorkflowConfigurationBuilder.new(default_status: @default_status)
        workflow_config = builder.build_workflow_config(symbolized_config)
        workflow = create_consolidated_workflow(workflow_config)
        Rails.logger.info "Created: #{scenario_name}"
        workflow
      rescue => e
        Rails.logger.error "Failed to create '#{scenario_name}': #{e.class} - #{e.message}"
        Rails.logger.error "Backtrace: #{e.backtrace.first(5).join("\n  ")}"
        raise e
      end
    end
  end
end
