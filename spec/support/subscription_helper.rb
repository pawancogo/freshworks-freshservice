module SubscriptionHelper

	CARD_NUMBERS = { :valid => "4111111111111111", :invalid => "4119862760338320", 
										:no_funds => "4005519200000004"}


	def card_info(validity, expired)
		(card_details(validity, expired)).merge({ :address => address_details })
	end

	def card_details(validity, expired)
		{
			:number => CARD_NUMBERS[validity], 			
      :cvv => "123"
		}.merge!(:creditcard => { :month => "5", :year => (expired ? 2.years.ago.year : 2.years.from_now.year) })
	end

	def address_details
		{
			:address1 =>"SP Infocity", 
			:address2 =>"Perungudi", 
			:city =>"Chennai", 
			:state =>"Tamil Nadu", 
			:country =>"India", 
			:zip => "600096"
		}
	end

	def event_params(id, event, source="admin_console")
		{ 
			:content => { :subscription => { :id => id }, :customer => { :id => id }},
			:occurred_at => Time.now.utc.to_i,
			:event_type => event,
			:source => source
		}
	end

	def reseller_portal_params
		{
			:timestamp => Time.now.getutc.to_i,
			:user_name => AppConfig[:reseller_portal][:user_name],
			:password => AppConfig[:reseller_portal][:password],
			:shared_secret => AppConfig[:reseller_portal][:shared_secret]
		}
	end

	def active_merchant_card_object
		card = { :number => CARD_NUMBERS[:valid], :verification_value => "123", :month => "1", 
			:year => 2.years.from_now.year }
	end

	def chargebee_response
		{:subscription=>
		  {:id=>"1",
		   :plan_id=>"gardenfeb2018_annual",
		   :plan_quantity=>1,
		   :status=>"active",
		   :current_term_end=>(Time.zone.now + 2.months).to_i,
		   :created_at=>1377510791,
		   :started_at=>1377510791,
		   :has_scheduled_changes=>false,
		   :object=>"subscription",
		   :due_invoices_count=>0,
		   :trial_start=>(Time.now - 1).to_i,
		   :trial_end=>Time.now.to_i,
		   :current_term_start=>(Time.zone.now + 1.months).to_i,
		   :activated_at=>(Time.now + 2).to_i
		   },
		 :customer=>
		  {:id=>"1",
		   :first_name=>"Mr. Lance Bahringer",
		   :email=>"sample@freshservice.com",
		   :company=>"Test Account",
		   :auto_collection=>"on",
		   :taxability=>"taxable",
		   :object=>"customer",
		   :card_status=>"valid",
		   :excess_payments=>0,
		   :allow_direct_debit=>false,
		   :created_at=>1517507470,
		   :payment_method=>{:card=>'HDFC'},
		   :account_credits=>2,
		   :refundable_credits=>3
			},
		 :card=>
		  {:status=>"valid",
		   :gateway=>"chargebee",
		   :iin=>"411111",
		   :last4=>"1111",
		   :card_type=>"visa",
		   :expiry_month=>12,
		   :expiry_year=> 2.years.from_now.year,
		   :object=>"card",
		   :masked_number=>"************1111",
		   :customer_id=>"1",
		   :billing_addr1=>'No.7',
		   :billing_addr2=>'Smith street',
		   :billing_city=>'Melbourne',
		   :billing_state=>'Queensland',
		   :billing_country=>'Australia',
		   :billing_zip=>'123',
		   :reference_id=>'abc123'
			}
		}
	end
end
