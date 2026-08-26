account = Account.current
def self.vendor_data
    [
        { :name => "Apple", :address1 => "1 Infinite Loop",  :address2 => "",  :country => "United States",  :state => "California", :city => "Cupertino", :zip => "95014" },
        { :name => "Dell", :address1 => "1 Dell Way",  :address2 => "",  :country => "United States",  :state => "Texas", :city => "Round Rock", :zip => "78664"},
        { :name => "Logitech", :address1 => "7700 Gateway Blvd",  :address2 => "",  :country => "United States",  :state => "California", :city => "Newark", :zip => "94560"},
        { :name => "Freshworks", :address1 => "2950 S Delaware St Suite 201", :address2 => "", :country => "United States", :state => "California", :city => "San Mateo", :zip => "94401" },
        { :name => "Microsoft"}
    ]
end
unless account.cloned_account?
Itil::Vendor.seed_many(:account_id, :name,
    vendor_data.map do |v|
        {
            :account_id => account.id,
            :name => v[:name],
            :description => ""
        }
    end
)

Address.seed_many(:account_id, :addressable_id,
    vendor_data.map do |v|
        {
            :first_name => "",
            :last_name => "",
            :address1 => v[:address1],
            :address2 => v[:address2],
            :country => v[:country],
            :state => v[:state],
            :city => v[:city],
            :zip => v[:zip],
            :account_id => account.id,
            :addressable_id => account.itil_vendors.find_by(name: v[:name]).id,
            :addressable_type => "Itil::Vendor"
        }
    end
)
end
