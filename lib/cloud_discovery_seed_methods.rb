# frozen_string_literal: true
module CloudDiscoverySeedMethods
  def self.create_ci_type(data, parent_hash, depth, has_sandbox, curr_account)
    prod_account = curr_account
    data.each do |ci_type|
      prod_account.make_current
      parent_type = parent_hash[ci_name(ci_type[:parent_name], prod_account.id)]
      type_info = prod_account.ci_types.new(
        name: ci_name(ci_type[:name], curr_account.id),
        description: ci_type[:description],
        label: ci_type[:label],
        is_default: 1,
        parent_ci_type: parent_type.id,
        ancestry: get_ancestry(parent_type),
        ref_id: ci_type[:ref_id],
        ancestry_depth: depth
      )
      type_info.disabled = true if parent_type.disabled
      type_info.instance_variable_set('@cd_migration', true) # To skip before create callback check_parent_visibility
      type_info.save!
      save_sb_value(curr_account, type_info, Cmdb::CiType) if has_sandbox
    end
  end

  # rubocop:disable Metrics/AbcSize
  def self.create_field_info(cloud_field_data, parent_types, has_sandbox, curr_account)
    prod_account = curr_account
    cloud_field_data.each do |f|
      curr_account.make_current
      ci_type_id = parent_types[ci_name(f[:parent_name], curr_account.id)].id
      f_name = "#{f[:name].gsub(/\s/, '_').gsub(/\W/, '').downcase}"
      choices = f[:choices]
      field_info = prod_account.ci_type_fields.new(
        name: "#{f_name}_#{ci_type_id}", label: f[:label],
        description: f[:description], field_type: "default_#{f_name}", position: f[:position],
        required: f[:required], table_name: f[:table_name], column_name: f[:column_name],
        ci_type_id: ci_type_id, choices: [], col_type: f[:col_type], field_options: f[:field_options])
      field_info.save!
      save_sb_value(curr_account, field_info, Cmdb::CiTypeField) if has_sandbox
      create_field_choices(choices, field_info, has_sandbox, curr_account) if f[:col_type].eql?('dropdown') && choices.present?
    end
  end
  # rubocop:enable Metrics/AbcSize

  def self.create_field_choices(choice_data, field_info, has_sandbox, curr_account)
    choice_data.each_with_index do |choice, index|
      c = choice[0]
      index += 1
      choice_info = field_info.picklist_values.new(value: c, position: index)
      choice_info.save!
      if has_sandbox
        save_sb_value(curr_account, choice_info, Cmdb::PicklistValue)
      end
    end
  end

  def self.save_sb_value(prod_account, data, model)
    sandbox_account_id = prod_account.sandbox_account_id
    Sharding.select_sandbox_shard do
      Account.fetch_by_id(sandbox_account_id).make_current
      field_data = data.serializable_hash({ except: Sandbox::Constants::FILTER_COLUMNS })
      if model.eql?(Cmdb::CiType)
        name = field_data['name']
        col_items = name.split('_')[0..-2].push(sandbox_account_id)
        field_data['name'] = col_items.join('_')
      end
      column_data = field_data.keys
      value_data = field_data.values
      model.import column_data, [value_data], validate: false, on_duplicate_key_ignore: true
    end
    prod_account.make_current
  end

  # rubocop:disable Style/IfUnlessModifier
  def self.get_ancestry(ci_type)
    var = ci_type.id.to_s
    unless ci_type.is_root?
      var = "#{get_ancestry(ci_type.parent)}/#{var}"
    end
    var
  end

  # rubocop:enable Style/IfUnlessModifier

  def self.ci_name(name, account_id)
    "#{name.gsub(/\s/, '_').downcase}_#{account_id}"
  end

  # rubocop:disable Style/EachWithObject
  def self.parent_types_hash(data, curr_account)
    parent_type_names = data.map { |h| ci_name(h[:parent_name], curr_account.id) }.uniq
    parent_types = curr_account.ci_types.where(name: parent_type_names)
    parent_types.inject({}) do |types_hash, type|
      types_hash[type.name] = type
      types_hash
    end
  end

  # rubocop:enable Style/EachWithObject

  def self.create_ci_relation_types(cd_relations_data, has_sandbox, curr_account)
    seed_relations(cd_relations_data, curr_account)
  end

  def self.seed_relations(cd_relations_data, account)
    relations_data = []
    cd_relations_data.map do |f|
      relations_data.push({ account_id: account.id, forward_relationship: f[:forward_relationship], backward_relationship: f[:backward_relationship], is_default: true })
    end
    Cmdb::RelationshipType.seed_many(:account_id, :forward_relationship, :backward_relationship, relations_data)
  end

  def self.clear_sandbox_cache(curr_account)
    sandbox_account_id = curr_account.sandbox_account_id
    Sharding.select_sandbox_shard do
      sb_account = Account.fetch_by_id(sandbox_account_id).make_current
      sb_ci_type = sb_account.ci_types.first
      sb_ci_type.safe_send('clear_cache') # sandbox import does not trigger callbacks, manually invoking clear cache
      sb_ci_type.safe_send('clear_ci_types_memcache')
    end
    curr_account.make_current
  end
end
