# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/app/services/itil_business_rule/configs_save_service.rb"

RSpec.describe ItilBusinessRule::ConfigsSaveService, type: :unit do
  let(:service_class) { ItilBusinessRule::ConfigsSaveService }
  let(:base_params) do
    {
      name: 'TestProblemBizRule2',
      description: '',
      module_type: 'problem',
      user_type: 'agent',
      form_type: 'new_form',
      is_reversible: true,
      is_validation: false,
      condition_data: {
        all: [
          { name: 'status', operator: 'includes', value: ['1'], evaluate_on: 'problem' },
          { name: 'priority', operator: 'includes', value: ['2'], evaluate_on: 'problem' }
        ]
      },
      action_data: {
        action: [
          { name: ['impact'], property: 'show' },
          { name: ['group_id'], property: 'mandate' }
        ]
      },
      state: 'inactive',
      rule_type: 'client_side'
    }
  end

  context 'success' do
    it 'delegates to Create and returns success' do
      item = double('BusinessRule')
      allow(ItilBusinessRule::Services::SaveBusinessRule::Create)
        .to receive(:call).with(params: base_params, config_id: nil)
        .and_return({ success: true, item: item })

      result = service_class.new(params: base_params, action: :create).call
      expect(result).to eq({ success: true, item: item })
    end
  end

  context 'failure' do
    it 'propagates failure result from Create' do
      failure_obj = double('Failure')
      allow(ItilBusinessRule::Services::SaveBusinessRule::Create)
        .to receive(:call).with(params: base_params, config_id: nil)
        .and_return({ success: false, item: failure_obj })

      result = service_class.new(params: base_params, action: :create).call
      expect(result).to eq({ success: false, item: failure_obj })
    end
  end
end
