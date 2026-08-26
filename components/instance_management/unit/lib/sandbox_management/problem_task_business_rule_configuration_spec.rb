# frozen_string_literal: true
module SandboxManagement
  class Configuration
    def initialize(_business_rule = nil)
    end
  end
end

module ItilBusinessRule
  module InstanceManagement
    module Concerns
      module ConfigExportConcern; end
      module ConfigImportConcern; end
    end
  end

  module Services
    module InstanceManagement
      module TaskBusinessRuleHelper; end
    end
  end
end

require "#{ROOT}/components/instance_management/lib/sandbox_management/problem_task_business_rule_configuration"

RSpec.describe SandboxManagement::ProblemTaskBusinessRuleConfiguration, type: :unit do
  subject(:config) { described_class.new('BusinessRule') }

  describe '#module_name' do
    it 'returns :problem_task' do
      expect(config.module_name).to eq(:problem_task)
    end
  end
end
