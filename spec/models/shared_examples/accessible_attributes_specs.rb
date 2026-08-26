shared_examples_for :AccessibleAttributesSpecs do |attr_accessible, attr_protected|

	attr_accessible.each do |attribute|
		
		it "should be able to mass assign attribute #{attribute}" do
			# TODO: Migrate this test to strong params?
			# (subject.accessible_attributes.try(:include?, attribute) || subject.protected_attributes.try(:exclude?, attribute)).should be true
		end

	end

	attr_protected.each do |attribute|
		
		it "should not be able to mass assign attribute #{attribute}" do 
			# TODO: Migrate this test to strong params?
			# (subject.accessible_attributes.try(:exclude?, attribute) || subject.protected_attributes.try(:include?, attribute)).should be true
		end

	end

end