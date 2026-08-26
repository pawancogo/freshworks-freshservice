# frozen_string_literal: true

module Software::AppCategoryConstants
	# To avoid load object
	LOAD_OBJECT_EXCEPT = [:suggest].freeze

	# Fields
	SUGGEST_FIELDS = %w(q qf search_term no_of_results).freeze

end
