# frozen_string_literal: true

require 'spec_helper'

RSpec.describe InstanceManagement::Modules::ChangeRiskProfileConfiguration, type: :model do
  it 'subclasses sandbox change risk profile configuration' do
    expect(described_class.superclass).to eq(SandboxManagement::ChangeRiskProfileConfiguration)
  end

  it 'is assignable where the sandbox class is expected' do
    expect(described_class.new({ model: nil })).to be_a(SandboxManagement::ChangeRiskProfileConfiguration)
  end
end
