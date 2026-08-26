# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ChangeBusinessRuleTransformer do
  it 'should return field_type' do
    module_handler = ChangeBusinessRuleTransformer.new
    expect(module_handler.send(:field_type)).to eq(:change)
    expect(module_handler.send(:field_type, 'Itil::ChangeAnalysisField')).to eq(:change_analysis)
    expect(module_handler.send(:field_type, 'Itil::ChangeField')).to eq(:change)
  end

  it 'should return field_module_type' do
    module_handler = ChangeBusinessRuleTransformer.new
    expect(module_handler.send(:field_module_type, :requester)).to eq(:UserFieldConfiguration)
    expect(module_handler.send(:field_module_type, :change_analysis)).to eq(:ChangeAnalysisFieldConfiguration)
    expect(module_handler.send(:field_module_type)).to eq(:ChangeFieldConfiguration)
  end

  it 'should return transform_action_names which is in hash format' do
    module_handler = ChangeBusinessRuleTransformer.new
    action_data = { name: ['change_impact'] }
    # allow_any_instance_of(InstanceManagement::Modules::ChangeBusinessRuleConfiguration)
    #   .to(receive(:field_api_name)).with('change_impact', :change).and_return('Impact')
    # allow_any_instance_of(InstanceManagement::Modules::ChangeBusinessRuleConfiguration)
    #   .to(receive(:field_name_type)).with('change_impact').and_return('change_analysis')
    allow_any_instance_of(InstanceManagement::Modules::ChangeBusinessRuleConfiguration)
      .to(receive(:field_api_name_type)).with('change_impact').and_return({ name: 'impact', type: :change_analysis })
    expect(module_handler.send(:transform_action_names, action_data))
      .to(eq({ name: [{ name: 'impact', type: :change_analysis }]}))
  end

  it 'should return proper field name type' do
    module_handler = ChangeBusinessRuleTransformer.new
    expect(module_handler.send(:field_api_name_type, 'change_impact')).to(eq({ name: 'impact', type: :change_analysis }))
  end

  it 'should return proper field api name' do
    module_handler = ChangeBusinessRuleTransformer.new
    expect(module_handler.send(:field_api_name_type, 'impact')).to(eq({ name: 'impact', type: :change }))
  end
end
