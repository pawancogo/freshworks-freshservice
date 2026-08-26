module CustomMatcher  
  RSpec::Matchers.define :include_all do |expected_attributes|
    match do |actual|
      expected_attributes.all? do |attribute|
        actual.include? attribute
      end
    end
  end

  RSpec::Matchers.define :contain_element_with_attribute do |expected_attributes|
    match do |array|
      array.any? do |element|
        expected_attributes.all? { |key, value| element[key] == value }
      end
    end
  end
end
