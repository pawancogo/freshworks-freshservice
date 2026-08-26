shared_examples_for :PopulateRequester do

	it "should create requester and associate when a valid email is given" do 
		subject.email = (email = Faker::Internet.email)
		subject.save.should be true
		requester = User.find_by(email: email)
		subject.requester_id.should be_eql requester.id
	end

	it "should get the requester and update, when email of existing user given" do 				
		requester = add_new_user(@account)
		subject.email = requester.email
		subject.save.should be true
		subject.requester_id.should be_eql requester.id
	end

	it "should not save when invalid email is given" do
		subject.email = 'a!@gml.com'
		subject.save.should be false
    subject.errors["base"][0].should be_eql "Requester should have a valid email address"
  end

end