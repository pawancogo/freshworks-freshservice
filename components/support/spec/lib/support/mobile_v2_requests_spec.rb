# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::MobileV2Requests do

  describe '#matches?' do
    context 'when mobile_v2 param present' do
      it 'returns true' do
        request = ActionDispatch::TestRequest.create('QUERY_STRING' => 'mobile_v2=true')
        constraint = Support::MobileV2Requests.new
        expect(constraint.matches?(request)).to be true
      end
    end
    context 'when mobile_v2 param not present' do
      it 'returns false' do
        request = ActionDispatch::TestRequest.create
        constraint = Support::MobileV2Requests.new
        expect(constraint.matches?(request)).to be false
      end
    end
  end
end
