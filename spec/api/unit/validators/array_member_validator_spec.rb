# frozen_string_literal: true
require 'spec_helper'

class ArrayMemberValidatorSpec < MockTestValidation
  include(ActiveModel::Validations)
end

RSpec.describe ArrayMemberValidator do

  it 'should raise invalid_options if target is not an hash' do
    class InvalidOptions < MockTestValidation
      include ActiveModel::Validations
      attr_accessor :attribute1
      validates :attribute1, array_member: { target: [] }
    end

    obj = InvalidOptions.new
    obj.attribute1 = [1, 2]
    expect { obj.valid? }.to raise_error(RuntimeError, 'invalid options')
  end

  it 'should not raise error in case of no method available' do
    class InvalidMethod < MockTestValidation
      include ActiveModel::Validations
      attr_accessor :attribute1
      validates :attribute1, array_member: { target: { 0 => :invalid_method } }
    end

    obj = InvalidMethod.new
    obj.attribute1 = [1, 2]
    expect { obj.valid? }.not_to raise_error
  end

  it 'should not raise error if targets hash is neither symbol nor hash' do
    class InvalidTargetOptions < MockTestValidation
      include ActiveModel::Validations
      attr_accessor :attribute1
      validates :attribute1, array_member: { target: { 0 => [] } }
    end

    obj = InvalidTargetOptions.new
    obj.attribute1 = [1, 2]
    expect { obj.valid? }.not_to raise_error
  end

  it 'should not raise error if targets validation method is not an hash' do
    class InvalidNestedOptions < MockTestValidation
      include ActiveModel::Validations
      attr_accessor :attribute1
      validates :attribute1, array_member: { target: { 0 => { array_member: :invalid_method? } } }
    end

    obj = InvalidNestedOptions.new
    obj.attribute1 = [1, 2]
    expect { obj.valid? }.not_to raise_error
  end
end
