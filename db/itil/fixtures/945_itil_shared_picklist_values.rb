account = Account.current

def self.shared_picklist_data
[
{:shareable_id => Account.current.id, :shareable_type => "Account", :value => "Hardware",
  :choices => [["Computer", "Computer", [["Mac", "Mac"], ["PC", "PC"]]], ["Printer", "Printer", []], ["Phone", "Phone", []], 
  ["Peripherals", "Peripherals", [["Router", "Router"], ["Switch", "Switch"], ["Access point", "Access point"]]]]
},
{:shareable_id => Account.current.id, :shareable_type => "Account", :value => "Software",
  :choices => [["MS Office", "MS Office", []], ["Adobe Reader", "Adobe Reader", []], ["Windows", "Windows", []], ["Chrome", "Chrome", []]]
},
{:shareable_id => Account.current.id, :shareable_type => "Account", :value => "Network",
  :choices => [["Access", "Access", []], ["Connectivity", "Connectivity", []]]
},
{:shareable_id => Account.current.id, :shareable_type => "Account", :value => "Other"}
]
end

Itil::SharedPicklistValue.seed_many(:account_id, :value, true,
  shared_picklist_data.each_with_index.map do |f, i|
    field_hash = {
    :account_id => account.id,
    :shareable_id => f[:shareable_id],
    :shareable_type => f[:shareable_type],
    :position => i+1,
    :value => f[:value],
    :field_type => 1,
    :choices => f[:choices] || []
    }
    field_hash
  end
)