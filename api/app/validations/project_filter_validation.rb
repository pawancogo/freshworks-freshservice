class ProjectFilterValidation < FilterValidation

  attr_accessor :filter

  validates :filter, custom_inclusion: { in: ApiProjectConstants::FILTER_VALUES }

end