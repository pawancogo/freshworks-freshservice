account = Account.current

def self.cabs_data
  [
    { :name => "Change Planning", :description => "Change Plan Acceptance Board " },
    { :name => "Release Acceptance", :description => "Release Acceptance Board" }
  ]
end

unless account.cloned_account?
  Itil::Cab.seed_many(:account_id, :name,
    cabs_data.map do |f|
      {
        account_id: account.id,
        description: f[:description],
        name: f[:name]
      }
    end
  )

  agent = account.agents.first.user

  AgentGroup.seed_many(:account_id, :user_id, :group_id,
    account.cabs.map do |cab|
      {
        account_id: account.id,
        user_id: agent.id,
        group_id: cab.id
      }
    end
  )
end