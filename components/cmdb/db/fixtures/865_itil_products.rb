account = Account.current

def self.product_data
	[
		{ :name => "Apple MacBook Air 13", :manufacturer => "Apple", :ci_type => "Laptop"},
		{ :name => "Dell 22-inch Monitor", :manufacturer => "Dell", :ci_type => "Monitor"},
		{ :name => "Logitech M705 Wireless Mouse", :manufacturer => "Logitech", :ci_type => "Consumable"}
	]
end
unless account.cloned_account?
  Itil::Product.seed_many(:account_id, :name,
    product_data.map do |f|
      {
        account_id: account.id,
        name: f[:name],
        manufacturer: f[:manufacturer],
        acq_mode: Itil::Product::MODE_KEYS_BY_TOKEN[:both],
        ci_type_id: account.ci_types.find_by(label: f[:ci_type]).id
      }
    end
  )
end
