# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Offboarding::InitiatorFormField, type: :model do
  describe '#prefered_ff_col' do
    let(:form_field) { described_class.new(name: field_name) }

    context "when the name is 'cf_employee_email'" do
      let(:field_name) { 'cf_employee_email' }

      it "returns 'lf_bigint_email'" do
        expect(form_field.prefered_ff_col).to eq('lf_bigint_email')
      end
    end

    context "when the name is not 'cf_employee_email'" do
      let(:field_name) { 'other_field_name' }

      it 'returns nil' do
        expect(form_field.prefered_ff_col).to be_nil
      end
    end
  end
end
