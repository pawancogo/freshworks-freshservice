module Asset::RefIdHelper

	# #Example: parent_ref_id: Computer's Ref ID
	# >> increment_ref_id 115005000000000, 115005065000000 #--> last ref id is default ref id
	# => 115005101000000
	# >> increment_ref_id 115005000000000, 115005165000000 #--> last ref id is custom ref id
	# => 115005166000000
	def increment_ref_id parent_ref_id, last_ref_id
		parent_ref_id ||= child_max_level = 0
		child_max_level = Asset::RefIdHelper.get_remaining_digits_and_level(parent_ref_id).first
		last_ref_id = parent_ref_id + child_max_level/10 if(last_ref_id % child_max_level/(10**2) < child_max_level/(10**3))
		last_ref_id + (child_max_level/(10**3))
	end

	def parent_and_max_ref_id current_account, parent_ci_type
		parent_and_max = current_account.ci_types.select("max(ref_id) ref_id").
			where(["parent_ci_type = ? OR id = ?", parent_ci_type, parent_ci_type]).
			order("parent_ci_type ASC").
			group(:parent_ci_type).to_a
		{ :parent_ref_id => parent_and_max.first.ref_id, :parent_max_ref_id => parent_and_max.last.ref_id }
	end

	# These methods are used only for root level custom ci types.
	def custom_max_ref_id_and_count
		Cmdb::CiType.where(ancestry: nil, is_default: false).select('max(ref_id) max_ref_id, count(ref_id) count').first
	end

	def increment_custom_ref_id max_ref_id
		cust_ref_id = 201 * 10**12 # 201000000000000 - minimum/first available ref_id for custom root ci types.
		( max_ref_id && max_ref_id >= cust_ref_id ) ? (max_ref_id + 10**12) : cust_ref_id
	end

	def self.get_remaining_digits_and_level ref_id
		remaining_digit = remaining_level = 0
		(0..5).reverse_each { |i| break if(ref_id % (remaining_level = 10**(remaining_digit = (i*3))) == 0) }
		return remaining_level, remaining_digit
	end

	def ref_id_fql_conditions
		[
			{ 'name' => 'ci_type_ref_id', 'operator' => 'is_greater_than_or_equal', 'value' => ref_id },
			{ 'name' => 'ci_type_ref_id', 'operator' => 'is_less_than_or_equal', 'value' => Cmdb::CiType.max_ref_id(ref_id).to_i }
		]
	end

	module ClassMethods
		def max_ref_id ref_id = self.ref_id
			to_be_replaced =  Asset::RefIdHelper.get_remaining_digits_and_level(ref_id).last
			ref_id.to_s[0..-(to_be_replaced+1)] << "9" * to_be_replaced
		end
	end

	def self.included(clazz)
		clazz.extend ClassMethods
	end
end
