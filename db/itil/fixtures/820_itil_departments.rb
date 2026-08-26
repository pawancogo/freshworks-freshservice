account = Account.current
unless account.cloned_account?
def self.departments_data
  [
    { :name => "Development", :description => "Development Team" },
    { :name => "Sales", :description => "Sales Team" },
    { :name => "Customer Support", :description => "Support Team" },
    { :name => "Finance", :description => "Finance Team" },
    { :name => "HR", :description => "HR Team" },
    { :name => "Operations", :description => "Operations Team" },
    { :name => "IT", :description => "IT Service Team" }
  ]
end

Itil::Department.seed_many(:account_id, :name, :description,
  departments_data.map do |f|
    {
      :account_id => account.id,
      :description => f[:description],
      :name => f[:name]
    }
  end
)
end
