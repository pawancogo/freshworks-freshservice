# frozen_string_literal: true
require_relative '../../spec_helper'

describe MultiLingual::OutdateTranslations, 'Outdate Translation Concern' do

  it 'Class methods return default values' do
    class TestService < ApiValidation
      include MultiLingual::OutdateTranslations
    end
    test_object = TestService.new({})
    expect(test_object.send(:outdate_translations?)).to eq(false)
    expect(test_object.send(:keys_to_be_nullified)).to eq([])
  end
end
