module Asset::Cache::CiType

  def included_ci_type_cache(account_id=Account.current.id)
    MemcacheKeys.fetch(included_ci_key(account_id)) { 
      ci_types = fetch_type_ids(account_id)
      if ci_types.any?
        incl_type_ids = ci_types.select { |e| [Cmdb::CmdbConstants::CI_TYPES[:ec2],Cmdb::CmdbConstants::CI_TYPES[:rds]].include?(e.ref_id) }.map(&:id)
        incl_type_ids.push(*ci_types.select { |e| e.ancestry =~ /\/(#{incl_type_ids[0]}|#{incl_type_ids[1]})((\/.+)?)$/ }.map(&:id))
      end
      incl_type_ids || []
    }
  end

  def excluded_ci_type_cache(account_id=Account.current.id)
    MemcacheKeys.fetch(excluded_ci_key(account_id)) {
      # excluding 'other devices' asset type and it's child types
      Cmdb::CiType.where('ref_id >= ? AND ref_id <= ?', Cmdb::CmdbConstants::CI_TYPES[:other_devices], Cmdb::CiType.max_ref_id(Cmdb::CmdbConstants::CI_TYPES[:other_devices])).map(&:id)
    }
  end

  def clear_ci_types_cache(account_id=Account.current.id)
    @asset_ci_types = nil
    MemcacheKeys.delete_from_cache included_ci_key(account_id)
    MemcacheKeys.delete_from_cache excluded_ci_key(account_id)
  end

  def visible_subtree
    return @visible_subtree if defined?(@visible_subtree)
    ref_id_max = self.class.max_ref_id(self.ref_id).to_i
    @visible_subtree = self.class.find_from_cache(:all).select {|citype| (self.ref_id..ref_id_max).cover?(citype.ref_id) }
  end

  def visible_subtree_ids
    visible_subtree.map(&:id)
  end

  def visible_subtree_ref_ids
    visible_subtree.map(&:ref_id)
  end

  module ClassMethods
    def clear_from_cache
      MemcacheKeys.delete_from_cache(MemcacheKeys.key(:cmdb_ci_types_by_id, Account.current.id))
      MemcacheKeys.delete_from_cache(MemcacheKeys.key(:cmdb_ci_types_by_ref_id, Account.current.id))
      Account.current.instance_variable_set("@ci_types_cache", nil)
      Account.current.instance_variable_set("@ci_type_by_ref_cache", nil)
    end

    def find_from_cache(args, suppress_errors=false)
      result = nil
      if args.is_a?(Symbol) && args == :all
        result = ci_types_by_id_cache.values
      elsif args.key? :id
        result = ci_types_by_id_cache[args[:id].to_i]
      elsif args.key? :ids
        result = ci_types_by_id_cache.values.select { |ci_type| args[:ids].include?(ci_type.id) }
      elsif args.key? :ref_id
        result = ci_types_by_ref_id_cache[args[:ref_id].to_i]
      end
      suppress_errors ? result : (result || (raise ActiveRecord::RecordNotFound))
    end

    # Caching only Services, Cloud and Hardware subtree Ci Types to be used in Discovery related modules and service awareness.
    # Giving this public access; To be used directly (bypassing find_from_cache method) in Discovery related modules
    def ci_types_by_ref_id_cache
      cache_value = Account.current.instance_variable_get("@ci_type_by_ref_cache")
      return cache_value if cache_value.present?
      key = MemcacheKeys.key(:cmdb_ci_types_by_ref_id, Account.current.id)
      Account.current.instance_variable_set("@ci_type_by_ref_cache", MemcacheKeys.fetch(key) {  Cmdb::CiType.where(ci_types_ref_id_range_query_builder [Cmdb::CmdbConstants::CI_TYPES[:services], Cmdb::CmdbConstants::CI_TYPES[:cloud], Cmdb::CmdbConstants::CI_TYPES[:hardware]]).order(:ref_id).index_by { |type| type.ref_id } })
      Account.current.instance_variable_get("@ci_type_by_ref_cache")
    end

    # Caching only visible/enabled Ci Types.
    def ci_types_by_id_cache
      cache_value = Account.current.instance_variable_get("@ci_types_cache")
      return cache_value if cache_value.present?
      key = MemcacheKeys.key(:cmdb_ci_types_by_id, Account.current.id)
      Account.current.instance_variable_set("@ci_types_cache", MemcacheKeys.fetch(key) { Cmdb::CiType.visible.order(:ref_id).each_with_object({}) { |type, hsh| hsh[type.id] = type } })
      Account.current.instance_variable_get("@ci_types_cache")
    end

    private

      #root ci_type's entire spectrum will be the range.
      def ci_types_ref_id_range_query_builder(ref_ids)
        condn_str = " "
        ref_ids.each do |ref_id_start|
          condn_str << " or " if condn_str.present?
          ref_id_end = ref_id_start.to_s[0..2] << ("9" * 12) #padding "9" for all the sub levels below root
          condn_str << "ref_id between #{ref_id_start} and #{ref_id_end}"
        end
        condn_str << " "
      end
  end

  def self.included(base)
    base.extend ClassMethods
  end

  private

  def included_ci_key(account_id)
    MemcacheKeys::INCLUDED_CI_TYPES % { :account_id => account_id }
  end

  def excluded_ci_key(account_id)
    MemcacheKeys::EXCLUDED_CI_TYPES % { :account_id => account_id }
  end

  def fetch_type_ids(account_id)
    return @asset_ci_types if @asset_ci_types
    @asset_ci_types = Cmdb::CiType.joins(["JOIN cmdb_ci_types as types ON (cmdb_ci_types.account_id=types.account_id) 
        and (types.ancestry LIKE CONCAT('%/',cmdb_ci_types.id,'/%') or types.ancestry LIKE CONCAT('%/',cmdb_ci_types.id) 
        or types.id = cmdb_ci_types.id)"])
      .where(["cmdb_ci_types.ref_id in (?) and cmdb_ci_types.account_id = ? ",
        [Cmdb::CmdbConstants::CI_TYPES[:other_devices],Cmdb::CmdbConstants::CI_TYPES[:ec2],Cmdb::CmdbConstants::CI_TYPES[:rds]], account_id])
      .select("types.id,types.ancestry,types.ref_id").to_a
  end

end
