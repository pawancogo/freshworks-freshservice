# frozen_string_literal: true
require 'rails_helper'

RSpec.describe SanitizeSetter, instance_management: true do
  class SanitizeTestModel < ApplicationRecord
    include SanitizeSetter

    self.table_name = :cloned_instances
    attr_accessor :name

    sanitize_setter :name
  end

  let(:model) { SanitizeTestModel.new }


  describe '#name=' do
    context 'when the value is a string' do
      it 'sanitizes the value before setting it' do
        model.name = '<script>alert("Hello")</script>'.dup
        model_attr = model.attributes
        expect(model_attr['name']).to eq 'alert("Hello")'
      end
    end

    context 'when the value is not a string' do
      it 'sets the value as is' do
        model.name = 123
        model_attr = model.attributes
        expect(model_attr['name']).to eq '123'
      end
    end
  end
end
