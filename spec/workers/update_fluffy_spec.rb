# frozen_string_literal: true
require 'spec_helper'

RSpec.describe UpdateFluffy do
  it 'Should create fluffy account' do
    allow_any_instance_of(Fluffy::AccountsV2Api).to receive(:add_application).with(any_args).and_return('true')
    described_class.new.perform({ account_id: 1, action: 'create_account', granularity: 'HOUR'})
  end

  it 'Should update fluffy account' do
    allow_any_instance_of(Fluffy::AccountsV2Api).to receive(:update_application).with(any_args).and_return('true')
    described_class.new.perform({ account_id: 1, action: 'update_account', granularity: 'HOUR'})
  end
end
