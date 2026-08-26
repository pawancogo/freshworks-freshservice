# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Itil::ChangeConstants do
  describe '#approval_status_list_name_for' do
    context 'when method is called' do
      it 'should return the selected statuses' do
        result = Itil::ChangeConstants.approval_status_list_name_for
        expect(result.size).to eq(3)
        expect(result).to contain_exactly([1, "Approved"], [2, "Rejected"], [3, "Cancelled"])
      end
    end
  end
end
