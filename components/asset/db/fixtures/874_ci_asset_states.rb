account = Account.current
unless account.cloned_account?
  type_field = account.ci_type_fields.find_by(field_type: "default_asset_state")

  Cmdb::CiTypeFieldValues.seed_many(:account_id, :state_id, :ci_type_field_id,
    Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES.each_with_index.inject([]) do |arr, (data, index)|
      arr << { state_id: index + 1, name: data[0], is_default: true, account_id: account.id, ci_type_field_id: type_field.id }
    end
  )
end
