module Contract::Cache::ContractType

  def cmdb_contract_types_from_cache(account=Account.current)
    MemcacheKeys.fetch(contract_type_key(account)) { 
      Cmdb::ContractType.select("id, name, is_default, contract_type_id, approval_required")
        .where(account_id: account.id).to_a
    }
  end

  def clear_cmdb_contract_types_cache(account=Account.current)
    MemcacheKeys.delete_from_cache contract_type_key(account)
  end

  def contract_type_by_id(cntr_type_id)
    contract_types_from_cache[cntr_type_id]
  end

  def contract_types_from_cache(account = Account.current)
    @contract_types ||= (MemcacheKeys.fetch(contract_type_by_id_key(account)) do
      Cmdb::ContractType.all.each_with_object({}) { |type, res| res[type.contract_type_id] = type }
    end)
  end

  def clear_contract_type_by_id_cache(account = Account.current)
    @contract_types = nil
    MemcacheKeys.delete_from_cache contract_type_by_id_key(account)
  end

  def contract_type_fields_from_cache(contract_type, account=Account.current)
    MemcacheKeys.fetch(contract_type_fields_key(account, contract_type)) { 
      Cmdb::ContractTypeField.where(account_id: account.id, contract_type_id: contract_type.id, deleted: false)
        .includes(:custom_field_choices).order(:position).to_a
    }
  end

  def clear_contract_type_fields_cache(contract_type, account=Account.current)
    MemcacheKeys.delete_from_cache contract_type_fields_key(account, contract_type)
  end

  private
    def contract_type_key(account)
      MemcacheKeys::CONTRACT_TYPES % { :account_id => account.id }
    end

    def contract_type_by_id_key(account)
      MemcacheKeys.key(:cmdb_contract_type_by_id, account.id)
    end

    def contract_type_fields_key(account, contract_type)
      MemcacheKeys::CONTRACT_TYPE_FIELDS % {:account_id => account.id, :contract_type_id => contract_type.contract_type_id}
    end

end
