# frozen_string_literal: true
require 'spec_helper'
RSpec.describe Itil::ReleaseField, type: :model do
  it 'should split the label of the field' do
    problemfield = described_class.new(label: '    label   test   ', name: 'label test', field_type: 'custom_text')
    problemfield.validate!
    expect(problemfield.label).to eq('label   test')
  end
end
