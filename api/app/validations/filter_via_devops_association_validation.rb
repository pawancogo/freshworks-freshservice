# frozen_string_literal: true
class FilterViaDevopsAssociationValidation < FilterValidation
  include DevopsPlatform::Constants
  attr_accessor :devops_entities

  validates :devops_entities, data_type: { rules: Array, allow_nil: false, required: true },
                                          array: { data_type: { rules: Hash }, hash: {
                                            ids: { data_type: { rules: Array, required: true, allow_nil: false },
                                                   array: { custom_numericality: { only_integer: true, greater_than: 0 } },
                                                   custom_length: { maximum: MAXIMUM_ALLOWED_IN_SEARCH_FOR_IDS_LIMIT, message: :array_too_long, element_type: 'IDs' } },
                                            devops_type: { data_type: { rules: String, allow_nil: false, required: true }, custom_inclusion: { in: ALLOWED_OBJECT_TYPE } },
                                            devops_source: { data_type: { rules: String, allow_nil: false, required: true }, custom_inclusion: { in: SUPPORTED_APPLICATION_TYPES } }
                                          } },
            custom_length: { maximum: MAXIMUM_SEARCH_QUERY_LIMIT, message: :array_too_long, element_type: 'IDs' }
end
