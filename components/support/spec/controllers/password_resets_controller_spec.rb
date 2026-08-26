require 'spec_helper'

describe PasswordResetsController do
  include MobileHelper
	setup :activate_authlogic

	before_all do
		test_user = add_test_agent(@account, {role: @account.roles.find_by(name: 'Admin')&.id})
		@test_email = test_user.email
	end

	let(:params) { {:format =>'nmobile'} }

	it "should render a new PasswordReset form" do
		get :new
		response.body.should =~ /redirected/
	end

	it "should create new password" do
		Sidekiq::Worker.clear_all
		Sidekiq::Testing.fake! do
			post :create, params: { email: @test_email }
			flash[:notice].should eql "Instructions to reset your password have been emailed to you. Please check your email."
			response.body.should =~ /redirected/
			job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
			expect( job.size == 1 )
		end
	end

	it "should create new password" do
		Sidekiq::Worker.clear_all
		Sidekiq::Testing.fake! do
			post :create,params: {  email: @test_email }, format: 'nmobile'
			response.body.should =~ /Instructions to reset your password have been emailed to you. Please check your email./
			expect(response).to be_successful
			job = Sidekiq::Queues.jobs_by_queue["deliver_emails_trial"]
			expect( job.size == 1 )
		end
	end

	it "should not create new password" do
		post :create, params: { :email => "invalid_user@notregistered.com" }
		flash[:notice].should eql "Instructions to reset your password have been emailed to you. Please check your email."
		response.body.should =~ /redirected/
	end

	it "should not create new password" do
		post :create, params: { :email => Faker::Internet.email }, :format => 'nmobile'
		json_response.should include("server_response","reset_password")
		json_response["server_response"].should be_eql("Instructions to reset your password have been emailed to you. Please check your email.")
		json_response["reset_password"].should be_eql("failure")
	end

	it "should edit existing password" do
		user = @account.users.find_by(email: @test_email)
		token = user.perishable_token
		get :edit, params: { :id => token }
		response.body.should =~ /Change My Password/
		expect(response).to be_successful
	end

	it "should not edit existing password" do
		get :edit, params: { :id => "5xkWZy3vNrn5674389tJFm" }
		flash[:notice].should eql "We're sorry, but we could not locate your account. If you are having issues try copying and pasting the URL from your email into your browser or restarting the reset password process."
		response.body.should =~ /redirected/
	end

	it "should throw access denied error when trying to access edit password page of blocked agent" do
    begin
      user = @account.users.find_by(email: @test_email)
      user.blocked = true
      user.save
      token = user.perishable_token
      get :edit, params: { id: token }
      response.body.should =~ /redirected/
    end
	end

	it "should update existing password" do
		user = @account.users.find_by(email: @test_email)
		token = user.perishable_token
		put :update, params: { :id => token, :user =>{:password =>"hello123456", :password_confirmation => "hello123456" } }
		flash[:notice].should eql "Password successfully updated"
		response.body.should =~ /redirected/
	end

	it "should throw access denied error when trying to update password of blocked agent" do
    user = @account.users.find_by(email: @test_email)
    user.blocked = true
    user.save
    token = user.perishable_token
    put :update, params: { id: token, user: { password: 'hello123456', password_confirmation: 'hello123456' } }
    response.body.should =~ /redirected/
	end

end
