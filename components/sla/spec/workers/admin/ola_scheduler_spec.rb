# frozen_string_literal: true
require_relative '../../spec_helper'

describe Admin::OlaScheduler do

  setup :activate_authlogic

  it { is_expected.to be_processed_in :ola_scheduler }

  it 'should return job_type as ola' do
    obj = Admin::OlaScheduler.new
    obj.perform({ subscription_type: :trial })
    response = obj.safe_send(:job_type)
    expect(response).to be(:ola)
  end
end