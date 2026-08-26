# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::HomeHelper, type: :helper do
  class Test
    include Admin::HomeHelper
  end

  subject { Test.new }

  describe '#admin_home_invoke_helper_methods' do
    context 'when account mode is itsm' do
      it 'extends the helper with the correct module based on account mode' do
        expect(subject).to receive(:extend).with(Admin::ItsmHomeHelper)
        subject.admin_home_invoke_helper_methods
      end
    end

    context 'when account mode is msp', account_mode: :msp do
      it 'extends the helper with the correct module based on account mode' do
        expect(subject).to receive(:extend).with(Admin::MspHomeHelper)
        subject.admin_home_invoke_helper_methods
      end
    end
  end
end
