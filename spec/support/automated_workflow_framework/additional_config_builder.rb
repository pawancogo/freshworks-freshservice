# frozen_string_literal: true
module AutomatedWorkflowFramework
  class AdditionalConfigBuilder
    def initialize
      @current_column = 1
    end

    def build_simple_config(event_id, node_ids)
      config = { event_id => { c: '1', r: '1' } }
      @current_column = 1

      node_ids.each do |node_id|
        @current_column += 1
        config[node_id] = { c: @current_column.to_s, r: '1' }
      end
      config
    end

    def reset
      @current_column = 1
    end
  end
end
