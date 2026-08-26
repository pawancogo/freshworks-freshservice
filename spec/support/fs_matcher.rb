module FsMatcher

	RSpec::Matchers.define :be_url do |expected|
		match do |actual|
			URI.parse(actual) rescue false
		end
	end 

	%W(api_key probe_id error errors).each do |key|
		RSpec::Matchers.define "be_discovery_response_with_success_and_#{key}" do |expected|
			match do |actual|
				expect(actual).to be_successful
				data = JSON.parse actual.body
				data['success'].should be expected[:success]
				expect(data['success']).to be(expected[:success])
				expect(data[key]).to eq(expected[key.to_sym])
			end
		end
	end

	RSpec::Matchers.define :require_login do
		match do |actual|
			expect(actual).to be_successful
			data = JSON.parse actual.body
			expect(data['require_login']).to be(true)
		end
	end

	RSpec::Matchers.define :be_successful_with_body do |expected|
		match do |actual|
			expect(actual).to be_successful
			expect(actual.body).to match(expected) if expected
		end
	end
end