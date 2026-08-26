shared_examples_for :ActivitiesSpecs do |supported_actions|

	if supported_actions[:initial]

		describe "create activity" do

			it "should create created activity" do
				subject.save!
				activity_check :initial
			end

		end

	end

	if supported_actions[:destroyed]

		describe "destroy activity" do

			it 'should create destroyed activity' do
				subject_object = subject
        subject_object.save!
				subject_object.destroy
				activity_check :destroyed
			end

		end

	end

	def activity_check state
		activity = Helpdesk::Activity.last
		activity.description.should be_eql description[state]
		activity.notable.should == notable
	end

end