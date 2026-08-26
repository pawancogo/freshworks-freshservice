account = Account.current

def self.contract_type_data
	[	
    { :name => "Lease", :description => "", :contract_type_id => 1, :approval_required => 0 },
    { :name => "Maintenance", :description => "", :contract_type_id => 2, :approval_required => 0 },
		{ name: "Software License", description: "", contract_type_id: 3, approval_required: 0 },
		{ name: 'Warranty', description: '', contract_type_id: 4, approval_required: 0 }
	]
end

Cmdb::ContractType.seed_many(:account_id,:name,
  contract_type_data.map do |type|
  	{
  		:account_id => account.id,
  		:name => type[:name],
  		:description => type[:description],
  		:contract_type_id => type[:contract_type_id],
  		:is_default => true,
      :approval_required => type[:approval_required] || 1
  	}
  end
)
account.clear_cmdb_contract_types_cache if !Rails.env.production?
