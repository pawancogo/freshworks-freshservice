# frozen_string_literal: true

# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      class BusinessRuleExportBase
      end

      module TaskBusinessRuleHelper
      end
    end
  end
end

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/change_task_business_rule_export"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ChangeTaskBusinessRuleExport, type: :unit do
  let(:business_rule) { instance_double('BusinessRule') }
  let(:result_hash) { {} }
  subject(:exporter) { described_class.new(business_rule: business_rule, result_hash: result_hash) }

  describe '#module_name' do
    it 'returns :change_task' do
      expect(exporter.module_name).to eq(:change_task)
    end

    it 'returns :change_task regardless of type parameter' do
      expect(exporter.module_name(:anything)).to eq(:change_task)
    end
  end
end
