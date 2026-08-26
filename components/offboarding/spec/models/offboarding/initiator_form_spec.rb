# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Offboarding::InitiatorForm do

  describe '#new' do
    # test initialize for new component will change tests onceb biz logics are added
    it 'test initialize for new component offboarding form' do
      offboarding_form = described_class.new()
      offboarding_form.should_not be_nil
      expect(offboarding_form.account_id).to be_eql(@account.id)
    end
  end
end
