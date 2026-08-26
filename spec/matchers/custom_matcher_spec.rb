# frozen_string_literal: true

require 'spec_helper'

RSpec.describe CustomMatcher do
  include CustomMatcher

  describe 'include_all' do
    it 'passes when all expected attributes are present in the actual array' do
      actual = %w[id source priority status]
      expect(actual).to include_all(%w[id source priority status])
    end

    it 'passes when some expected attributes are present in the actual array' do
      actual = %w[id source priority status]
      expect(actual).to include_all(%w[id source])
    end

    it 'fails when not all expected attributes are present in the actual array' do
      actual = %w[id source priority status]
      expect(actual).not_to include_all(%w[id phone])
    end

    it 'passes when expected_attributes is empty' do
      actual = %w[id source priority status]
      expect(actual).to include_all([])
    end

    it 'fails when actual is empty and expected_attributes is not' do
      actual = []
      expect(actual).not_to include_all(%w[name email])
    end

    it 'passes when both actual and expected_attributes are empty' do
      actual = []
      expect(actual).to include_all([])
    end

    it 'fails when actual has attributes in different case than expected' do
      actual = %w[id source priority status]
      expect(actual).not_to include_all(%w[Name Source Priority])
    end
  end

  describe 'contain_element_with_attribute' do
    before_all do
      @first_name = Faker::Name.name
      @last_name = Faker::Name.name
      @id = rand(1..100)
      @place = Faker::Name.name
    end
    it 'passes when at least one element in the array matches all key-value pairs in the expected attributes' do
      id = Faker::Number.digit
      array = [
        { name: @first_name, id: @id },
        { name:  @last_name, id: id}
      ]
      expect(array).to contain_element_with_attribute(name: @first_name, id: @id)
      expect(array).to contain_element_with_attribute(name: @first_name)
      expect(array).to contain_element_with_attribute(id: @id)
      expect(array).to contain_element_with_attribute(name: @last_name, id: id)
      expect(array).to contain_element_with_attribute(name: @last_name)
      expect(array).to contain_element_with_attribute(id: id)
    end

    it 'fails when no elements in the array match all key-value pairs in the expected attributes' do
      array = [
        { name: @first_name, id: @id },
        { name: @last_name, id: @id }
      ]
      expect(array).not_to contain_element_with_attribute(name: Faker::Name.name, id: Faker::Number.digit)
    end

    it 'fails when the array is empty' do
      array = []
      expect(array).not_to contain_element_with_attribute(name: Faker::Name.name, id: Faker::Number.digit)
      expect(array).not_to contain_element_with_attribute(name: Faker::Name.name)
      expect(array).not_to contain_element_with_attribute(id: Faker::Number.digit)
    end

    it 'passes when an element matches expected attributes but has extra keys' do
      array = [{ name: @first_name, id: @id, city: @place }]
      expect(array).to contain_element_with_attribute(name: @first_name, id: @id)
      expect(array).to contain_element_with_attribute(name: @first_name, city: @place)
      expect(array).to contain_element_with_attribute(id: @id, city: @place)
    end

    it 'fails when data types in expected attributes do not match' do
      array = [{ name: @first_name, id: @id }] # name is string and id is integer
      expect(array).not_to contain_element_with_attribute(name: @first_name, id: @id.to_s)
      expect(array).not_to contain_element_with_attribute(name: @first_name.to_sym, id: @id) # expecting string for name
      expect(array).not_to contain_element_with_attribute(name: @first_name.to_sym, id: @id.to_s) # expecting integer for id
    end

    it 'fails when not all expected key-value pairs are matched' do
      array = [{ name: @first_name, id: @id }]
      expect(array).not_to contain_element_with_attribute(name: Faker::Name.name, id: @id) # wrong name
      expect(array).not_to contain_element_with_attribute(name: @first_name, id: Faker::Number.digit) # wrong id
    end

    it 'fails when expected key-value pairs are nested within the element' do
      array = [{ user: { name: @first_name, id: @id } }]
      expect(array).not_to contain_element_with_attribute(name: @first_name) # simple key-value, not nested
      expect(array).not_to contain_element_with_attribute(id: @id)
    end
  end
end
