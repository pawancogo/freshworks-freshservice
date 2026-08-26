require 'spec_helper'

describe Admin::DynamicNotificationTemplatesController do
	setup :activate_authlogic

	before_all do
		@email_notifications = @account.email_notifications
		@test_notification = @email_notifications.find_by(notification_type: "1")
		@test_notification.update({:outdated_requester_content => true})
		@test_translation = FactoryBot.build(:dynamic_notification_templates)
		@test_translation.save
	end

	before(:each) do
		@sample_subject = Faker::Lorem.words(number: 10).join(" ")
		@sample_message = Faker::Lorem.paragraphs(number: 2).join(" ")
		@request.env['HTTP_REFERER'] = '/categories'
		login_admin
	end

	it "should create a new notification translation" do
		put :update, params: { :dynamic_notification_template => { :language =>"10",
										:category =>"1", :active =>"true", :email_notification_id =>"3",
										:subject=> "new Dutch subject", :description=>"new Dutch subject", :outdated=>"0"}}
		@account.dynamic_notification_templates.find_by(language: "10").subject.should eql "new Dutch subject"
	end

	it "should update a notification translation" do
		put :update, params: { :id => @test_translation.id,
			:dynamic_notification_template =>{
				:description => "updated french new ticket notification",
				:subject => "updated french new ticket notification"
			}}
		@test_translation.reload
		@test_translation.subject.should eql "updated french new ticket notification"
	end

	it "should mark translation up-to-date" do
		translation = FactoryBot.create(:dynamic_notification_templates, outdated: true)
		put :update, params: { id: translation.id, dynamic_notification_template: {outdated: false}}
		translation.reload.outdated.should eql false
	end

	it "should mark translation outdated" do
		translation = FactoryBot.create(:dynamic_notification_templates, outdated: false)
		put :update, params: {id: translation.id, dynamic_notification_template: {outdated: true}}
		translation.reload.outdated.should eql true
	end

	it "should make parent notification up-to-date" do
		@test_notification.dynamic_notification_templates.each do |n|
			n.update({:outdated => false})
		end
		dynamic_notification_category = @test_notification.dynamic_notification_templates.map(&:category)
		@test_notification.reload
		if dynamic_notification_category.include?(DynamicNotificationTemplate::CATEGORIES[:agent])
			@test_notification.outdated_agent_content.should eql false
		elsif dynamic_notification_category.include?(DynamicNotificationTemplate::CATEGORIES[:requester])
			@test_notification.outdated_requester_content.should eql false
		end
	end

end
