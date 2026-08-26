account = Account.current
def self.default_data
  [
    { :name => "DB - 5", :description => "Declining Balance 5 Years", :depreciation_type => Cmdb::CmdbHelper::DEPRECIATION_TYPE_OPTIONS_BY_TOKEN[:declining_balance]},
    { :name => "SL - 5", :description => "Straight Line 5 Years", :depreciation_type => Cmdb::CmdbHelper::DEPRECIATION_TYPE_OPTIONS_BY_TOKEN[:straight_line]},
    { :name => "SYD - 5", :description => "Sum Of Years with 5 Years", :depreciation_type => Cmdb::CmdbHelper::DEPRECIATION_TYPE_OPTIONS_BY_TOKEN[:sum_of_years_digit]}
  ]
end

unless account.cloned_account?
  Cmdb::Finance::Depreciation.seed_many(:account_id, :name,
    default_data.map do |f|
      {
        account_id: account.id,
        name: f[:name],
        description: f[:description],
        depreciation_type: f[:depreciation_type],
        months: 60
      }
    end
  )
end
