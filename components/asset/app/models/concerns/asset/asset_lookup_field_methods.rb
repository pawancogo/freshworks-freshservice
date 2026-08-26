# frozen_string_literal: true
module Asset::AssetLookupFieldMethods
  extend ActiveSupport::Concern

  module ClassMethods
    include LookupFields::Constants

    # Overridden
    def lookup_choices_for(search_string, conditions, persona, _include_workspace = false)
      return [] unless Account.current.features_included?(:cmdb)
      lookup_search(search_string, conditions, persona)&.map do |asset|
        result = { id: asset.id, value: asset.name, asset_tag: asset.asset_tag }
        # serial_number might be selected already while joining cmdb_ci_level_0_fields or cmdb_ci_level_0_fields might be preloaded while searching
        result[:serial_number] = (asset.try(Cmdb::CiLevel_0Field.serial_number_field) || asset.cmdb_ci_level_0_field.try(Cmdb::CiLevel_0Field.serial_number_field)) if asset.hardware?
        result
      end
    end

    # Overridden
    def lookup_clause(conditions, persona, _ = {})
      where_clause = fetch_where_clause(conditions, persona)
      join_clause = fetch_join_clause(conditions, persona)
      looking_up_level_field = lookup_level_field?(conditions)
      join_clause.push(sanitize(['LEFT OUTER JOIN cmdb_ci_level_0_fields ON cmdb_ci_level_0_fields.config_item_id = cmdb_config_items.id AND cmdb_ci_level_0_fields.account_id = cmdb_config_items.account_id AND cmdb_config_items.roots_ref_id = ?', Cmdb::CmdbConstants::CI_TYPES[:hardware]])) if looking_up_level_field
      scope = lookup_scoper(persona).where(account_id: Account.current.id).joins(join_clause).where(where_clause.join(' and '))
      scope = scope.select(Cmdb::CiLevel_0Field.serial_number_table_column) if looking_up_level_field
      scope.select('cmdb_config_items.*')
    end

    # Overridden
    def fetch_finder_clause(search_string, conditions = [])
      asset_finders_mapping = {name: 'cmdb_config_items.name', asset_tag: 'cmdb_config_items.asset_tag', Cmdb::CiLevel_0Field.serial_number_table_column => Cmdb::CiLevel_0Field.serial_number_table_column}
      asset_finders = [:name, :asset_tag]
      asset_finders.push(Cmdb::CiLevel_0Field.serial_number_table_column) if lookup_level_field?(conditions)
      asset_finders.each_with_object([]) do |attribute, finder_clause|
        finder_clause.push(sanitize([" #{asset_finders_mapping[attribute]} like ? ", "#{search_string}%"]))
      end
    end

    # Overridden
    def condition_name_mappings(query_type = nil)
      return {} if query_type.eql?(:freshquery)
      {'department_id' => 'cmdb_config_items.department_id', 'location_id' => 'cmdb_config_items.location_id', 'ci_type_id' => 'cmdb_config_items.ci_type_id', 'workspace_id' => 'cmdb_config_items.workspace_id', 'ci_type_ref_id' => 'cmdb_ci_types.ref_id'}
    end

    # Overridden
    def build_es_params(search_string, freshquery, page = 1, per_page = 30)
      {
        search_term: search_string,
        account_id: Account.current.id,
        size: per_page,
        from: per_page * (page.to_i - 1),
        freshquery: freshquery,
        include_asset_tag: true,
        include_serial_number: true
      }
    end

    # Overridden
    def build_es_models(type, conditions = [])
      if lookup_level_field?(conditions)
        { type => { model: name, associations: [:cmdb_ci_level_0_field] } }
      else
        super
      end
    end

    def lookup_level_field?(conditions = [])
      ci_type_condition_names = %w[ci_type_id ci_type_ref_id]
      ci_type_condition = conditions.find { |cond| ci_type_condition_names.include?(cond['name']) }
      return true if ci_type_condition.blank?

      check_hardware_config_item(ci_type_condition)
    end

    # key shouldn't be ending with '_id'
    def translated_key(key)
      i18n_key =  case key.to_sym
                  when :assets
                    Asset::CiTypeToAssetType.is_assets_enabled? ? "#{I18N_PREFIX_DS}#{key}" : "#{I18N_PREFIX_DS}config_items"
                  when :department
                    Account.current.msp_enabled? ? "#{I18N_PREFIX_COND}#{key}_msp" : "#{I18N_PREFIX_COND}#{key}"
                  when :ci_type
                    Asset::CiTypeToAssetType.is_assets_enabled? ? "#{I18N_PREFIX_COND}#{key}_assets" : "#{I18N_PREFIX_COND}#{key}"
                  else
                    "#{I18N_PREFIX_COND}#{key}"
                  end
      I18n.t(i18n_key)
    end

    def lookup_scoper(persona = nil)
      # User.current is nil for wf actions (placeholders)
      return active.where(department_id: User.current.department_ids) if User.current && !User.current.agent? && Account.current.msp_enabled?
      active
    end

    def lookup_search_scoper(persona = nil)
      query = []
      if Account.current.msp_enabled? && !User.current.agent?
        query = User.current.department_ids.each_with_object([]) do |dept_id, query|
          query.push(" department_id: #{dept_id} ")
        end
        # Shouldn't load any assets in choices for requesters without any department assigned in a MSP account.
        query = [' department_id: -1 '] if query.empty?
      end
      return [' deleted: false ', ' disabled: false '].push(" (#{query.join('or')}) ") if query.present?
      [' deleted: false ', ' disabled: false ']
    end

    def preload_lookup_fields(assets)
      references_cache = build_references_cache(assets)

      assets.each do |asset|
        Account.current.reference_ci_type_fields.each do |field|
          next unless asset.levelfield_values.key?(field.name)
          reference_id = asset.levelfield_values[field.name]
          next if reference_id.blank?
          asset.public_send("#{field.field_type}=", references_cache[field.field_type][reference_id])
        end
      end
    end

    # Overridden
    def fetch_where_clause(conditions, persona)
      _filters = supported_filters(persona)
      conditions.each_with_object([]) do |cond_hash, where_clause|
        next unless _filters.include?(cond_hash['name'].to_sym) || cond_hash['name'].eql?('workspace_id')

        handle_operators(cond_hash, where_clause)
      end
    end

    # Overridden
    def join_for

      { ci_type_ref_id: 'INNER JOIN cmdb_ci_types ON cmdb_config_items.ci_type_id = cmdb_ci_types.id' }
    end

    private

    def build_references_cache(assets)
      references_cache = {}

      Account.current.reference_ci_type_fields.each do |field|
        referenced_ids = assets.map { |asset| asset.public_send(field.table_name.singularize)&.public_send(field.column_name) }.compact.uniq
        table_mapping = Cmdb::AssetAssociationData::FIELD_TYPE_TO_REFERENCED_TABLE_MAPPING[field.field_type]
        references_cache[field.field_type] = referenced_field_values(table_mapping, referenced_ids) || {}  if referenced_ids.present?
      end

      references_cache
    end

    def handle_operators(cond_hash, where_clause)
      condition_name = mapped_condition_name(cond_hash['name'])
      value = cond_hash['value'].to_i
      case cond_hash['operator']
      when 'is'
        handle_is_operator(condition_name, value, where_clause)
      when 'is_greater_than_or_equal'
        where_clause.push(sanitize(["#{condition_name} >= ?", value]))
      when 'is_less_than_or_equal'
        where_clause.push(sanitize(["#{condition_name} <= ?", value]))
      else
        return
      end
    end

    private

    def check_hardware_config_item(ci_type_condition)
      case ci_type_condition['name']
      when 'ci_type_id'
        Account.current.ci_types.hardware.visible_subtree_ids.include?(ci_type_condition['value'].to_i)
      when 'ci_type_ref_id'
        Account.current.ci_types.hardware.visible_subtree_ref_ids.include?(ci_type_condition['value'].to_i)
      else
        return false
      end
    end

    def mapped_condition_name(name)
      condition_name_mappings[name] || name
    end

    def handle_is_operator(condition_name, value, where_clause)
      if value.eql?(0)
        where_clause.push(sanitize(["#{condition_name} IS NULL"]))
      else
        where_clause.push(sanitize(["#{condition_name} = ?", value]))
      end
    end
  end
end
