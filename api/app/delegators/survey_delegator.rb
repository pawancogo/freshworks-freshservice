class SurveyDelegator < BaseDelegator

	validate :name_uniqueness, if: -> { self[:name] }

	validate :has_response, if: -> {self[:id] && self[:response_count]}

	def name_uniqueness
			errors.add(:name_exists, :name_exists) if Account.current.surveys.where.not(id: self[:id]).exists?(name: self[:name].strip)
		end

		def has_response
			survey = Account.current.surveys.find(self[:id])
			errors.add(:response_exists, :response_exists) if survey.config[:options_count] != self[:response_count] && survey.results_count > 0
		end

end