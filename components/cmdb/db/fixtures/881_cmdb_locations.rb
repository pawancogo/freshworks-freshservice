account = Account.current

def self.cmdb_locations_level1_data
  [
    { :name => "America", :parent_name => nil},
    { :name => "Europe", :parent_name => nil},
    { :name => "Asia", :parent_name => nil},
    { :name => "Australia", :parent_name => nil}
  ]
end

def self.cmdb_locations_level2_data
  [
    { :name => "Canada", :parent_name => "America"},
    { :name => "US", :parent_name => "America"},
    { :name => "France", :parent_name => "Europe"},
    { :name => "United Kingdom", :parent_name => "Europe"},
    { :name => "Germany", :parent_name => "Europe"},
    { :name => "Italy", :parent_name => "Europe"},
    { :name => "India", :parent_name => "Asia"},
    { :name => "China", :parent_name => "Asia"},
    { :name => "Japan", :parent_name => "Asia"}
  ]
end

def self.locations_hash mapping_arr, account, key = :parent_name
  parent_location_names = mapping_arr.map { |h| h[key] }.uniq
  parent_locations = account.cmdb_locations.where(name: parent_location_names)
  parent_locations_hash = parent_locations.inject({}) do |locations_hash, location|
    locations_hash[location.name] = location
    locations_hash
  end
  parent_locations_hash
end

def self.get_ancestry(location)
  var = location.id.to_s
  if !location.is_root?
    var = "#{get_ancestry(location.parent)}/#{var}"
  end
  var
end
unless account.cloned_account?

Cmdb::Location.seed_many(:account_id,:name,
  cmdb_locations_level1_data.map do |f|
    {
      :account_id => account.id,
      :name => f[:name],
      :ancestry => nil,
      :ancestry_depth => 0
    }
  end
)

level2_parent_locations = locations_hash(cmdb_locations_level2_data, account)
Cmdb::Location.seed_many(:account_id,:name,
  cmdb_locations_level2_data.map do |f|
  	location = level2_parent_locations[f[:parent_name]]
    {
      :account_id => account.id,
      :name => f[:name],
      :ancestry => get_ancestry(location),
      :ancestry_depth => 1
    }
  end
)
end
