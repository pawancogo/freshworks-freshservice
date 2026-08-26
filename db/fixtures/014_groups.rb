Group.seed_many(:account_id, :name, [
    ['Incident Team', 'Incident Management Team'],
    ['Major Incident Team', 'Major Incident Management Team'],
    ['Service Request Fulfillment Team', 'Service Request Fulfillment Team'],
    ['Problem Management Team', 'Problem Management Team'],
    ['Change Team', 'Change Management Team'],
    ['Release Team', 'Release Management Team'],
    ['Database Team', 'Database Management Team'],
    ['Hardware Team', 'Hardware Management Team'],
    ['Capacity Management Team', 'Capacity Management Team'],
    ['Supplier Management Team', 'Supplier Management Team'],
    ['Service Design Team', 'Service Design Team']

  ].map do |f|
    {
      :account_id => Account.current.id,
      :name => f[0],
      :description => f[1],
    }
  end
)
