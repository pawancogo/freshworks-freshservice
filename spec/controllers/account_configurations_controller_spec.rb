require 'spec_helper'

describe AccountConfigurationsController do
  setup :activate_authlogic

  before_all do
    @test_name = Faker::Name.name
  end

  before(:each) do
    login_admin
  end

  it "should update the account configuration" do
    email = @account.account_configuration.contact_info[:email]
    put :update, params: {
      :account_configuration=>{ :contact_info=>{:first_name=> @test_name, :last_name=> @test_name, 
                                                :email=> email, :phone=>"23888880"},
                                :billing_emails=>{:invoice_emails=>["#{email}"]}
                              }
    }
    @account.reload
    flash[:notice].should eql "Account settings updated successfully!"
    @account.account_configuration.contact_info[:first_name].should eql "#{@test_name}"
    @account.account_configuration.contact_info[:phone].should eql "23888880"
  end

  it "should not update the account configuration without emailID" do
    initial_name = @account.account_configuration.contact_info[:first_name]
    put :update, params: {
      :account_configuration=>{ :contact_info=>{:first_name=> "Lee", :last_name=> "MinHo", 
                                                :email=> "", :phone=>"23881880"},
                                :billing_emails=>{:invoice_emails=>""}
                              }
    }
    flash[:error].should eql "Failed to update Account Settings!"
    @account.account_configuration.contact_info[:last_name].should_not eql "MinHo"
    @account.account_configuration.contact_info[:phone].should_not eql "23881880"
    @account.account_configuration.contact_info[:first_name].should eql initial_name
  end

  it 'should not update the account configuration with more than one invoice emails' do
    put :update, params: { account_configuration: { contact_info: { first_name: @test_name, last_name: @test_name, email: Faker::Internet.email, phone: Faker::Number.number(digits: 10) },
                                            billing_emails: { invoice_emails: [Faker::Internet.email, Faker::Internet.email] } } }
    flash[:error].should eql 'Failed to update Account Settings!'
    expect(@account.account_configuration.invoice_emails.size <= 1)
  end

  it "should update the account configuration without the invoice email" do
    number = Faker::Number.number(digits: 10)
    email = @account.account_configuration.contact_info[:email]
    put :update, params: {
      account_configuration: { contact_info: {first_name: @test_name, last_name: @test_name,
                                                email: email, phone: "#{number}"},
                                billing_emails: { invoice_emails: ""}
                              }
    }
    @account.reload
    flash[:notice].should eql "Account settings updated successfully!"
    @account.account_configuration.contact_info[:first_name].should eql "#{@test_name}"
    @account.account_configuration.contact_info[:phone].should eql "#{number}"
  end

  it 'should removed the subscription creation flag' do
    allow(Billing::Service::CustomerService.new).to receive(:update_customer_details).and_return(nil)
    @account.set_subscription_creation_failure_key
    put :update, params: {
      account_configuration: { contact_info: {first_name: @test_name, last_name: @test_name,
                                                email: @account.account_configuration.contact_info[:email], phone: "#{Faker::Number.number(digits: 10)}"},
                                billing_emails: { invoice_emails:  [Faker::Internet.email]}
                              }
    }
    @account.reload
    flash[:notice].should eql 'Account settings updated successfully!'
    expect(BaseRedis.key_exists?(Itil::RedisKeys::SUBSCRIPTION_CREATION_FAILED % {account_id: @account.id})).to be_falsey
  end
end