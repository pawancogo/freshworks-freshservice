account = Account.current
  
def self.product_vendor_data
	[
		{ :name => "Apple MacBook Air 13", :manufacturer => "Apple", :price => 1099, :warranty => 12},
		{ :name =>  "Dell 22-inch Monitor", :manufacturer => "Dell", :price => 87.50, :warranty => 36},
		{ :name => "Logitech M705 Wireless Mouse", :manufacturer => "Logitech", :price => 19.99}
	]
end
unless account.cloned_account?
  Itil::ProductVendor.seed_many(:account_id, :product_id, :vendor_id,
    product_vendor_data.map do |pv|
      {
        account_id: account.id,
        product_id: account.itil_products.find_by(name: pv[:name]).id,
        vendor_id: account.itil_vendors.find_by(name: pv[:manufacturer]).id,
        price: pv[:price],
        warranty_months: pv[:warranty]
      }
    end
  )
end
