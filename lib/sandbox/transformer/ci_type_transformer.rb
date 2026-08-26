class Sandbox::Transformer::CiTypeTransformer
  include Sandbox::Constants
  include Asset::RefIdHelper

  def transform_pre_creation_data(model_data)
    # Since file was written with prod account id replacing it to SB account id, so that custom fields will be field_<sb_acc_id>
    account_id = Account.current.id
    account_id = Thread.current[:clone_account] if Thread.current[:account_clone]
    replace_account_id(model_data, account_id)
    model_data
  end

  def transform_diff_calculation_data(model_data)
    # Since file was written with prod account id replacing it, so that it will not be shown as diff
    account_id = Account.current.prod_account_id
    replace_account_id(model_data, account_id)
  end

  def transform_data(hash_data, import_mapper_info)
    return unless @operation.eql?(OPERATION_ADDED)
    transform_ref_id(hash_data) unless Thread.current[:account_clone] || Thread.current[:v2_diff] || Thread.current[:sandbox_pk_transform]
    transform_ancestry(hash_data, import_mapper_info)
  end

  def transform_rs_data(model_obj, rs_import_info)
    replace_account_id(model_obj, Account.current.id)
    transform_ref_id(model_obj)
    transform_ancestry(model_obj, @import_mapper_info)
  end

  private

  def replace_account_id(model_data, account_id)
    original_value = model_data[FIELD_NAME_COLUMN]
    col_items = original_value.split('_')[0..-2].push(account_id)
    transformed_value = col_items.join('_')
    model_data[FIELD_NAME_COLUMN] = transformed_value
    model_data
  end

  def transform_ref_id(hash_data)
    unless( hash_data[:parent_ci_type] || hash_data[:is_default] )
      cust_ci_types = custom_max_ref_id_and_count
      hash_data[:ref_id] = increment_custom_ref_id cust_ci_types.max_ref_id
    else
      parent_and_max = parent_and_max_ref_id Account.current, hash_data[:parent_ci_type]
      hash_data[:ref_id] = increment_ref_id parent_and_max[:parent_ref_id], parent_and_max[:parent_max_ref_id]
    end
  end

  def transform_ancestry(hash_data, import_mapper_info)
    return if hash_data[:ancestry].nil?
    ancestor_ids = hash_data[:ancestry].split('/')
    ancestor_ids.each_with_index do |old_pk, ind|
      new_pk = import_mapper_info.dig(CMDB_CI_TYPE_MODEL.to_sym, old_pk.to_i)
      ancestor_ids[ind] = new_pk if new_pk.present?
    end
    hash_data[:ancestry] = ancestor_ids.join('/')
  end
end
