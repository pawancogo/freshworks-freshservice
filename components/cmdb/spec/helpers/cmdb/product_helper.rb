module Cmdb::ProductHelper
	def create_itil_product(params={},vendor_id = nil)
		test_product = FactoryBot.build(:itil_product,
			account_id: @account.id,
			name: params[:name] || Faker::Lorem.characters(number: 30),
			ci_type_id: params[:ci_type_id]||@account.ci_types.hardware.id,
			category_id: params[:category_id]||@account.ci_types.hardware.root_id,
			acq_mode: params[:acq_mode]||Itil::Product::MODES.sample[2],
			status: params[:status] || Itil::Product::STATUS_KEYS_BY_TOKEN[:production]
			)
		test_product.save!
		if vendor_id
			product_vendor = {:vendor_id => vendor_id,
						  :account_id => @account.id,
						  :price => 1000,
						  :warranty => 60,
						  :quantity => 5}
			test_product.product_vendors.create(product_vendor)
		end
		test_product.reload
	end

	def itil_create_product_asset(params={})
		cmdb_config_item = { 
					:name => "#{Faker::Lorem.words(number: 2).join}",
					:level_field_attributes => {
						"product_#{params[:category_id]}" => params[:id]
						},
					:ci_type_id => params[:ci_type_id],
					:group_id => params[:group_id]
		}
		config_item = @account.config_items.build(cmdb_config_item)
		config_item.user = @agent
		config_item.save
		config_item.reload
	end	

	def itil_product_create_params(name,id=nil)
		itil_create_params ={:itil_product => {
			:name => name,
			:description_html => "",
			:ci_type_id => @account.ci_types.hardware.id,
			:manufacturer => "#{Faker::Lorem.words(number: 1).join}",
			:depreciation_id => @account.cmdb_depreciations.first.id,
			:acq_mode => 3	
		}}
		itil_create_params[:id] = id unless id.nil?
		itil_create_params
	end
end

