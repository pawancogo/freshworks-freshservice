# frozen_string_literal: true

require_relative '../../spec_helper'
RSpec.describe Helpdesk::SlaPoliciesController do
  it "presence validations sla policy" do
    actual = Helpdesk::SlaPolicy.validators.map { |x| [x.class, x.attributes, x.options] }
    expected = [[ActiveRecord::Validations::PresenceValidator, [:name], {}], [ActiveRecord::Validations::PresenceValidator, [:account], {}]]
    expect(actual).to(eq(expected))
  end

  it 'validates name uniqueness' do
    sla_policy_attrs = { name: Faker::Lorem.word, account_id: Account.current.id }
    Helpdesk::SlaPolicy.upsert(sla_policy_attrs)
    invalid_slapolicy = Helpdesk::SlaPolicy.new(name: sla_policy_attrs[:name], account: Account.current)
    expect(invalid_slapolicy.save).to(be_falsey)
    expect(invalid_slapolicy.errors[:name]).to(include('has already been taken'))
  end
end
