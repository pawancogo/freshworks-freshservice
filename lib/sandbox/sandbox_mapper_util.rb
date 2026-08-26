# frozen_string_literal: true
module Sandbox::SandboxMapperUtil
  def mapper_prerequisite
    @current_account = Account.current
    prop = @current_account.is_sandbox? ? :prod_account_id : :id
    sb_account_id = @current_account.is_sandbox? ? Account.current.id : Account.current.sandbox_account_id
    prod_account_id = Account.current.safe_send(prop)
    return prod_account_id, sb_account_id
  end

  def execute_on_sandbox_mapper(operation, mapper_args, negative_args = {})
    result = nil
    begin
      prod_account_id, sb_account_id = mapper_prerequisite
      mapper_args[:account_id] ||= prod_account_id
      mapper_args[:sandbox_account_id] ||= sb_account_id if Account.current.sandbox_v3?
      mapper_args.delete_if { |k,v| [:workspace_id, :sandbox_account_id].include? k } unless Account.current.sandbox_v3?
      result = execute_mapper_query(operation, mapper_args, negative_args)
    rescue => e
       raise e
    ensure
       @current_account.make_current
       ActsAsTenant.current_tenant = @current_account
    end
    result
  end

  def execute_mapper_query(operation, mapper_args, negative_args = {})
    return execute_mapper_query_v3(operation, mapper_args, negative_args) if Account.current.sandbox_v3?
    return SandboxMapperData.find_by(mapper_args) if operation == :find
    return SandboxMapperData.create!(mapper_args) if operation == :create
    return SandboxMapperData.where(mapper_args).where.not(negative_args).load if operation == :find_list
    return SandboxMapperData.where(mapper_args).load.to_a if operation == :find_arr_list
  end

  def execute_mapper_query_v3(operation, mapper_args, negative_args = {})
    case
    when operation == :find
      execute_in_sandbox_shard { SandboxMapping.find_by(mapper_args) }
    when operation == :create
      execute_in_sandbox_shard { SandboxMapping.create!(mapper_args) }
    when operation == :find_list
      execute_in_sandbox_shard { SandboxMapping.where(mapper_args).where.not(negative_args).load }
    when operation == :find_arr_list
      if negative_args.present?
        execute_in_sandbox_shard do
          SandboxMapping.where(mapper_args).where.not(negative_args).load.to_a
        end
      else
        execute_in_sandbox_shard do
          SandboxMapping.where(mapper_args).load.to_a
        end
      end
    end
  end

  def sb_matching_prod_record_ids(model_class, prod_record_ids)
    prod_account = Account.current
    sandbox_account_id = prod_account.sandbox_account_id
    converted_prod_ids = []
    begin
      execute_in_sandbox_shard do
        ActsAsTenant.current_tenant = Account.fetch_by_id(sandbox_account_id).make_current
        mapper_args = { account_id: prod_account.id, module_name: model_class, mapper_key: 'import_mapper_info', prod_record_id: prod_record_ids}
        sb_prod_hash = SandboxMapping.where(mapper_args).pluck(:sb_record_id, :prod_record_id).to_h
        sb_record_ids = sb_prod_hash.keys
        sb_record_ids.concat(prod_record_ids).uniq!
        sb_record_ids = model_class.constantize.where({ account_id: sandbox_account_id, id: sb_record_ids }).load.to_a.collect(&:id)
        converted_prod_ids = sb_record_ids.map { |sb_id| sb_prod_hash[sb_id.to_s].nil?  ? sb_id : sb_prod_hash[sb_id.to_s].to_i }
      end
    ensure
      Account.reset_current
      prod_account.make_current
      ActsAsTenant.current_tenant = prod_account
    end
    converted_prod_ids
  end

  def execute_in_sandbox_shard
    Sharding.select_sandbox_shard do
      yield
    end
  end
end
