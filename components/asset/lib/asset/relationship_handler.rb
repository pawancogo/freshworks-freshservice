# frozen_string_literal: true
class Asset::RelationshipHandler
  def initialize(account)
    @account_id = account.id
  end

  def create(params) # params should be of format {primary_id: 123, primary_type: 'Cmdb::ConfigItem', secondary_id: 124, secondary_type: 'Cmdb::ConfigItem', relationship_id: 1}
    relationship_obj = Cmdb::CiRelationship.new(params)
    relationship_obj.account_id = @account_id
    {success: relationship_obj.save, relationship: relationship_obj}
  end
end
