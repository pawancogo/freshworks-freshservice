# frozen_string_literal: true
module ScenarioAutomationsTestHelper
  def scenario_list_pattern(scenarios)
    {
      scenario_automations: scenarios.each_with_object([]) do |scenario, arr|
        arr << {
          id: scenario.id,
          name: scenario.name,
          description: scenario.description,
          visibility: (scenario.visible_to_only_me? ? 'personal' : 'shared'),
          created_at: scenario.created_at.iso8601,
          updated_at: scenario.updated_at.iso8601,
          workspace_id: scenario.workspace_id
        }
      end
    }
  end
end
