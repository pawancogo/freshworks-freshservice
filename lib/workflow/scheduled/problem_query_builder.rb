# frozen_string_literal: true
class Workflow::Scheduled::ProblemQueryBuilder < Workflow::Scheduled::BaseQueryBuilder
  include Workflow::Scheduled::QueryBuilderHelperMethods

  def initialize(column_name)
    super(column_name)
  end

  def class_name
    Itil::Problem
  end

  def state_class_name
    Itil::ProblemState
  end

  def custom_field_class
    Itil::ProblemCustField
  end

  def module_type
    'problem'
  end

  def obtain_db_column
    super
    return direct_column(key) if direct_column?(key)
    return subject_or_description_column if subject_or_description_column?(key)
    return department_column if department_id?(key)
    return state_column(key) if state_column?(key)
    return description_column if description_column?(key)
    return custom_field_column_name(key)
  end
end
