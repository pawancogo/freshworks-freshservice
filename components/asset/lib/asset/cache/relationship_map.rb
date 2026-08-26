module Asset::Cache::RelationshipMap

	def self.relationship_types_cache
		MemcacheKeys.fetch(cmdb_relationship_types_key) { 
			Cmdb::RelationshipType.select("id, forward_relationship, backward_relationship, is_default").to_a
		}
	end

	def self.clear_rel_types_cache
		MemcacheKeys.delete_from_cache cmdb_relationship_types_key
	end

	private
		def self.cmdb_relationship_types_key
			MemcacheKeys::CMDB_RELATIONSHIP_TYPES % { :account_id => Account.current.id }
		end
end
