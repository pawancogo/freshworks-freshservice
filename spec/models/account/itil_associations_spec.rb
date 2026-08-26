# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Account, type: :model do
  describe 'itil problem associations' do
    it { is_expected.to have_one(:global_problem_form).class_name('Itil::GlobalProblemForm').inverse_of(:account) }
  end
end
