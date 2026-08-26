require 'spec_helper'
require 'sidekiq/testing'

describe AccountConfiguration do 
	
	# context "audit log" do
	#
	# 	before(:each) do
	# 		Sidekiq::Worker.clear_all
	# 		@account_configuration = @account.account_configuration
	# 		@account_configuration.instance_variable_set(:@central_changes, nil)
	# 	end
	# 	it "should enqueue job in sidekiq for changes in primary contact details" do
	# 		previous_info = @account_configuration.contact_info
	# 		new_info = {first_name: Faker::Name.name,last_name: Faker::Name.name, phone: previous_info[:phone], email: Faker::Internet.email}
	# 		@account_configuration.update(contact_info: new_info)
	# 		Sidekiq::Worker.jobs.select{ |process_id, thread_id|
	# 			if process_id == FreshPipe
	# 				job = thread_id[0]["args"][0]["params"]
	# 				first_name_array = [previous_info[:first_name], new_info[:first_name]]
	# 				last_name_array = [previous_info[:last_name], new_info[:last_name]]
	# 				email_array = [previous_info[:email], new_info[:email]]
	# 				changes = job["changes"]
	# 				expect(job["properties"]["id"]).to eq(nil)
	# 				expect(job["properties"]["name"]).to eq("Account Configuration")
	# 				expect(changes["first_name"]).to eq(first_name_array)
	# 				expect(changes["last_name"]).to eq(last_name_array)
	# 				expect(changes["phone"]).to eq(nil)
	# 				expect(changes["email"]).to eq(email_array)
	# 			end
	# 		}
	# 	end
	#
	# 	it "should enqueue job in sidekiq for changes in billing emails" do
	# 		previous_billing_emails = @account_configuration.billing_emails
	# 		new_billing_emails = {invoice_emails: [Faker::Internet.email]}
	# 		@account_configuration.billing_emails =  new_billing_emails
	# 		@account_configuration.save
	# 		Sidekiq::Worker.jobs.select{ |process_id, thread_id|
	# 			if process_id == FreshPipe
	# 				job = thread_id[0]["args"][0]["params"]
	# 				invoice_emails_array = [previous_billing_emails[:invoice_emails], new_billing_emails[:invoice_emails]]
	# 				changes = job["changes"]
	# 				expect(changes["invoice_emails"]).to eq(invoice_emails_array)
	# 				expect(changes["first_name"]).to eq(nil)
	# 				expect(changes["last_name"]).to eq(nil)
	# 			end
	# 		}
	# 	end
	# end

	describe '#should_hypertrail_consume?' do
		let(:account_configuration) { AccountConfiguration.new }
		context 'when action is :update' do
			let(:action) { :update }

			context 'when model_changes is blank' do
				let(:model_changes) { {} }
				it 'returns false' do
					expect(account_configuration.send(:should_hypertrail_consume?, action, model_changes)).to eq(false)
				end
			end

			context 'when model_changes is not blank' do
				let(:model_changes) { { some_key: 'some_value' } }

				it 'returns true' do
					expect(account_configuration.send(:should_hypertrail_consume?, action, model_changes)).to eq(true)
				end
			end
		end

		context 'when action is not :update' do
			let(:action) { :create }
			let(:model_changes) { { some_key: 'some_value' } }
			it 'returns true' do
				expect(account_configuration.send(:should_hypertrail_consume?, action, model_changes)).to eq(true)
			end
		end

		it "should update the subscription creation failure flag on invoice eamil update" do
			acc_configuration = @account.account_configuration
			allow(Billing::Service::CustomerService.new).to receive(:update_customer_details).and_return(nil)
			@account.set_subscription_creation_failure_key
			new_billing_emails = {invoice_emails: [Faker::Internet.email]}
			acc_configuration.billing_emails = new_billing_emails
			acc_configuration.save
			expect(BaseRedis.key_exists?(Itil::RedisKeys::SUBSCRIPTION_CREATION_FAILED % {account_id: @account.id})).to be_falsey
		end
	end
end
