# frozen_string_literal: true
require 'spec_helper'

# rubocop:disable all
RSpec.describe Journeys::ErmFlagHelper do
  it 'returns masked journey erm flags for an account' do
    expected_masked_value = 0
    Journeys::ErmFlagHelper::JOURNEY_ERM_FLAGS.each do |flag, value|
      allow(@account).to(receive(flag.to_s + '?').and_return(true))
      expected_masked_value ^= (1 << value)
    end
    result = Journeys::ErmFlagHelper.get_masked_erm_flags(@account)
    expect(result == expected_masked_value).to(eq(true))
  end
end