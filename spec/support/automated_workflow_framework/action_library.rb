# frozen_string_literal: true
module AutomatedWorkflowFramework
  class ActionLibrary
    include Singleton
    def initialize
      @actions = {}
      @loaded = false
      @load_time = nil
    end

    def load!
      return if @loaded
      library_file = Rails.root.join('spec/fixtures/workflow_nodes/action_library.yml')
      begin
        raw_data = YAML.load_file(library_file)
        raw_data['action_library'].each do |category, actions|
          next unless actions.is_a?(Hash)
          actions.each do |action_name, action_def|
            key = "#{category}.#{action_name}"
            processed_action = process_action_for_storage(action_def)
            @actions[key] = processed_action.freeze
          end
        end
        @loaded = true
      rescue StandardError => e
        puts "Error loading action library: #{e.message}"
        raise e
      end
    end

    def get(reference)
      load! unless @loaded
      @actions[reference]
    end
    def reset!
      @actions.clear
      @loaded = false
      @load_time = nil
    end
    def reload!
      reset!
      load!
    end

    private

    def process_action_for_storage(action_def)
      action = action_def.deep_symbolize_keys
      action[:email_to] = stringify_email_to_keys(action[:email_to]) if action[:email_to].is_a?(Hash)
      action
    end

    def stringify_email_to_keys(email_to_hash)
      {
        'user' => email_to_hash[:user],
        'rg_list' => email_to_hash[:rg_list],
        'sr_lookup_fields' => email_to_hash[:sr_lookup_fields],
        'external_emails' => email_to_hash[:external_emails],
        'ag_list' => email_to_hash[:ag_list],
        'lookup_data' => email_to_hash[:lookup_data],
      }
    end
  end
end
