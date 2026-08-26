# frozen_string_literal: true
require 'spec_helper'
module Itil
  RSpec.describe ApiPlanningFieldsValidation do
    it 'should verify description utf8 invalid sequences' do
      controller_params = { 'description' => +'Jos\\xE9 Iv\\xE1n Gardu\\xF1o C\\xE1rdenas' }
      allow_any_instance_of(String).to receive(:valid_encoding?).and_raise(Encoding::UndefinedConversionError.new)
      planning_fields = ApiPlanningFieldsValidation.new(controller_params)
      expect(planning_fields.valid?(:create)).to be_falsey
      expect(planning_fields.errors.key?(:utf8_invalid_sequences)).to(eq(true))
    end

    it 'should verify description' do
      controller_params = { 'description' => Faker::Lorem.sentence }
      planning_fields = ApiPlanningFieldsValidation.new(controller_params)
      expect(planning_fields.valid?(:create)).to be_truthy
      expect(planning_fields.errors.key?(:utf8_invalid_sequences)).to(eq(false))
    end
  end
end
