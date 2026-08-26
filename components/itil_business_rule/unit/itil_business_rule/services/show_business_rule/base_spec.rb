# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/show_business_rule/base"

RSpec.describe ItilBusinessRule::Services::ShowBusinessRule::Base, type: :unit do
  let(:config_id) { 42 }

  # Build a concrete subclass to implement abstract methods
  class DummyShowService < ItilBusinessRule::Services::ShowBusinessRule::Base
    private

    def module_name; :problem; end
    def meta_fields_list; %w[assets vendors owner_id requester_id reporting_manager_id department_id]; end
  end

  let(:scoper) { double('Scoper') }
  let(:field_validator) { class_double('ItilBusinessRule::Services::FieldValidator').as_stubbed_const }
  let(:list_scoper) { class_double('ItilBusinessRule::ListBusinessRulesService').as_stubbed_const }
  let!(:meta_data_builder_class) { class_double('ItilBusinessRule::Services::ShowBusinessRule::MetaDataBuilder').as_stubbed_const }

  let(:business_rule) do
    double('BusinessRule',
      condition_data: {
        'all' => [ { 'name' => 'status', 'value' => ['1'] }, { 'name' => 'owner_id', 'value' => ['10'] } ],
        'any' => []
      },
      action_data: {
        'action' => [
          { 'name' => ['assets'], 'values' => [1, 2] },
          { 'name' => ['vendors'], 'values' => [3] },
          { 'name' => ['department_id'], 'values' => [5] }
        ]
      }
    ).tap do |br|
      # Provide a backing rule_data hash for in-place mutation
      rule_data_container = { 'condition_data' => {}, 'action_data' => {} }
      allow(br).to receive(:[]).with('rule_data').and_return(rule_data_container)
      allow(br).to receive(:workspace_id).and_return(7)
    end
  end

  before do
    # Stub Users::Acl::PublicInterface.privilege? to avoid referencing User.current
    acl = class_double('Users::Acl::PublicInterface').as_stubbed_const
    allow(acl).to receive(:privilege?).and_return(false)

    list_service_instance = instance_double('ItilBusinessRule::ListBusinessRulesService')
    allow(list_scoper).to receive(:new).with(current_module: :problem, ws_context: true).and_return(list_service_instance)
    allow(list_service_instance).to receive(:default_scoper).and_return(scoper)
    allow(scoper).to receive(:find_by).with(id: config_id).and_return(business_rule)

    # Field validator defaults to not restricting
    allow(field_validator).to receive(:new).and_return(double(restricted_field_present?: false))
  end

  it 'Base#module_name raises NoMethodError' do
    base = described_class.new(config_id: config_id, list_scoper: list_scoper, field_validator: field_validator)
    expect { base.send(:module_name) }.to raise_error(NoMethodError)
  end

  it 'Base#meta_fields_list raises NoMethodError' do
    base = described_class.new(config_id: config_id, list_scoper: list_scoper, field_validator: field_validator)
    expect { base.send(:meta_fields_list) }.to raise_error(NoMethodError)
  end

  it 'calls scoper, transforms condition data, builds meta and returns result' do
    meta_builder_instance = instance_double('ItilBusinessRule::Services::ShowBusinessRule::MetaDataBuilder', meta_info: { meta: { test: true } })
    expect(meta_data_builder_class).to receive(:new).with(meta_fields_list: %w[assets vendors owner_id requester_id reporting_manager_id department_id], business_rule_config: business_rule).and_return(meta_builder_instance)
    service = DummyShowService.new(config_id: config_id, list_scoper: list_scoper, field_validator: field_validator)
    result = service.config_info

    expect(result[:item]).to eq(business_rule)
    expect(result[:meta_info]).to eq({ meta: { test: true } })
  end

  it 'filters restricted user fields from condition data' do
    # Make validator restrict owner_id
    allow(field_validator).to receive(:new).and_return(double(restricted_field_present?: true))
    allow(meta_data_builder_class).to receive(:new).and_return(instance_double('ItilBusinessRule::Services::ShowBusinessRule::MetaDataBuilder', meta_info: { meta: {} }))
    service = DummyShowService.new(config_id: config_id, list_scoper: list_scoper, field_validator: field_validator)
    service.config_info
    # Expect transform wrote filtered arrays into rule_data
    expect(business_rule['rule_data']['condition_data']).to eq({ 'all' => [], 'any' => [] })
  end

  it 'does not filter conditions when validator returns false (negative branch of filter_map)' do
    allow(Users::Acl::PublicInterface).to receive(:privilege?).and_return(true)
    allowing_validator = Class.new do
      def restricted_field_present?(_); false; end
    end
    allow(meta_data_builder_class).to receive(:new).and_return(instance_double('ItilBusinessRule::Services::ShowBusinessRule::MetaDataBuilder', meta_info: { meta: {} }))
    service = DummyShowService.new(config_id: config_id, list_scoper: list_scoper, field_validator: allowing_validator)
    service.config_info
    expect(business_rule['rule_data']['condition_data']).to eq({
      'all' => [ { 'name' => 'status', 'value' => ['1'] }, { 'name' => 'owner_id', 'value' => ['10'] } ],
      'any' => []
    })
  end

  it 'returns meta_info from meta data builder (including early returns)' do
    allow(business_rule).to receive(:condition_data).and_return({})
    allow(meta_data_builder_class).to receive(:new).and_return(instance_double('ItilBusinessRule::Services::ShowBusinessRule::MetaDataBuilder', meta_info: { meta: {} }))
    service = DummyShowService.new(config_id: config_id, list_scoper: list_scoper, field_validator: field_validator)
    result = service.config_info
    expect(result[:meta_info]).to eq({ meta: {} })
  end
end
