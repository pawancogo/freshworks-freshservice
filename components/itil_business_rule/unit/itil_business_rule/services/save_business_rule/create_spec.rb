# frozen_string_literal: true

module ItilBusinessRule
  module Services
    module SaveBusinessRule
      class Base
      end
    end
  end
end

require_relative '../../../../lib/itil_business_rule/services/save_business_rule/create'

RSpec.describe ItilBusinessRule::Services::SaveBusinessRule::Create, type: :unit do

  let(:item) { double('BusinessRule') }
  let(:params) do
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
      action_data: { action: [ { name: ['impact'], property: 'show' }, { name: ['group_id'], property: 'mandate' } ] },
      state: 'inactive',
      rule_type: 'client_side'
    }
  end

  let(:scoper) { instance_double('ActiveRecord::Relation') }

  let(:sanitized_params) do
    {
      name: 'TestProblemBizRule2',
      description: '',
      module_type: 3,
      user_type: 1,
      form_type: 1,
      rule_type: 1,
      state: 2,
      workspace_id: 1,
      flags: 1,
      rule_data: {
        condition_data: params[:condition_data],
        action_data: params[:action_data]
      }
    }
  end

  before do
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:initialize).and_return(true)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:scoper).and_return(scoper)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:validate_params).and_return({ success: true })
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:delegator_validation).and_return({ success: true })
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:assign_params).and_return(item)
    allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:sanitize_params).and_return(sanitized_params)
    allow(scoper).to receive(:maximum).with(:position).and_return(0)
    allow(scoper).to receive(:new).and_return(item)
    allow(item).to receive(:assign_attributes)
    allow(item).to receive(:position=)
  end

  context 'failure' do
    it 'returns failure when params validation fails' do
      allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:validate_params).and_return({ success: false, item: :invalid })
      expect(described_class.new(params: params).call).to eq({ success: false, item: :invalid })
    end

    it 'returns failure when delegator validation fails' do
      allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:validate_params).and_return({ success: true })
      allow_any_instance_of(ItilBusinessRule::Services::SaveBusinessRule::Base).to receive(:delegator_validation).and_return({ success: false, item: :delegator_invalid })
      expect(described_class.new(params: params).call).to eq({ success: false, item: :delegator_invalid })
    end

    it 'returns failure when save returns false' do
      allow_any_instance_of(described_class).to receive(:save_item).and_return({ success: false, item: item })
      expect(described_class.new(params: params).call).to eq({ success: false, item: item })
    end
  end

  context 'success' do
    it 'returns success when save succeeds' do
      allow_any_instance_of(described_class).to receive(:save_item).and_return({ success: true, item: item })
      expect(described_class.new(params: params).call).to eq({ success: true, item: item })
    end

    it 'sets position based on scoper maximum + 1' do
      allow(scoper).to receive(:maximum).with(:position).and_return(2)
      allow_any_instance_of(described_class).to receive(:save_item).and_return({ success: true, item: item })
      expect(described_class.new(params: params).call).to eq({ success: true, item: item })
      expect(item).to have_received(:position=).with(3)
    end
  end
end
