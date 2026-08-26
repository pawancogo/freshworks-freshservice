# frozen_string_literal: true

class Project::TaskFilterValidation < ApiValidation
  attr_accessor :filter

  validates :filter, custom_inclusion: { in: ApiProjectConstants::TASK_FILTER_VALUES }
end
