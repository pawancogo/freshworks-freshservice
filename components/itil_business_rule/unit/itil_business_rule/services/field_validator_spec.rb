# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/field_validator"

RSpec.describe ItilBusinessRule::Services::FieldValidator, type: :unit do
  subject(:validator) { described_class.new }

  let(:condition) { { 'evaluate_on' => 'current_user', 'name' => 'department_ids' } }

  before do
    # Stub constants and collaborators
    stub_const('ItilBusinessRule::Constants', Module.new) unless defined?(ItilBusinessRule::Constants)
    ItilBusinessRule::Constants.const_set(:USERS_META_FIELDS, %w[current_user current_entity]) unless ItilBusinessRule::Constants.const_defined?(:USERS_META_FIELDS)

    # ACL stub
    acl = class_double('Users::Acl::PublicInterface').as_stubbed_const
    allow(acl).to receive(:privilege?).and_return(false)
  end

  it 'returns false when ACL privilege is present' do
    allow(Users::Acl::PublicInterface).to receive(:privilege?).with(privilege: :manage_restricted_field_group_placeholders).and_return(true)
    # Avoid hitting Account by stubbing restricted_user_fields directly
    public_interface = instance_double('Users::Services::PublicInterface')
    klass = class_double('Users::Services::PublicInterface').as_stubbed_const
    allow(klass).to receive(:new).and_return(public_interface)
    allow(public_interface).to receive(:restricted_user_fields).and_return([])
    expect(validator.restricted_field_present?(condition)).to eq(false)
  end

  it 'returns false when evaluate_on is not a users meta field' do
    allow(Users::Acl::PublicInterface).to receive(:privilege?).and_return(false)
    expect(validator.restricted_field_present?({ 'evaluate_on' => 'problem', 'name' => 'department_ids' })).to eq(false)
  end

  it 'returns true when condition name is in restricted fields' do
    # restricted_user_fields returns objects with #name
    public_interface = instance_double('Users::Services::PublicInterface')
    klass = class_double('Users::Services::PublicInterface').as_stubbed_const
    allow(klass).to receive(:new).and_return(public_interface)
    allow(public_interface).to receive(:restricted_user_fields).and_return([double('Field', name: 'department_ids')])

    expect(validator.restricted_field_present?(condition)).to eq(true)
  end

  it 'returns false when condition name is not in restricted fields' do
    public_interface = instance_double('Users::Services::PublicInterface')
    klass = class_double('Users::Services::PublicInterface').as_stubbed_const
    allow(klass).to receive(:new).and_return(public_interface)
    allow(public_interface).to receive(:restricted_user_fields).and_return([double('Field', name: 'role_ids')])

    expect(validator.restricted_field_present?(condition)).to eq(false)
  end
end
