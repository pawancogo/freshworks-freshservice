# frozen_string_literal: true
module DevopsPlatform
  class AssociateEntityValidation < ApiValidation
    include Constants

    attr_accessor :application_type, :connection_id, :pull_request_urls, :work_item_urls, :pipeline_run_url, :application_config, :entity_type
    validates :application_type, required: true, custom_inclusion: {in: SUPPORTED_APPLICATION_TYPES}
    validates :connection_id, required: true, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true }
    with_options if: -> { entity_type == WORK_ITEM } do
      validates :work_item_urls, required: true, data_type: { rules: Array }, array: { data_type: { rules: ApiConstants::URL_REGEX } }
    end

    with_options if: -> { entity_type == PIPELINE_RUN } do
      validates :pipeline_run_url, required: true, data_type: { rules: String, allow_nil: false }, custom_format: { with: ApiConstants::URL_REGEX }
    end

    with_options if: -> { entity_type == PULL_REQUEST } do
      validates :pull_request_urls, required: true, data_type: { rules: Array }, array: { data_type: { rules: ApiConstants::URL_REGEX  } }
    end
    with_options if: -> { application_type == SUPPORTED_APPLICATION_TYPES[1] } do
      validates :application_config, required: true, data_type: { rules: Hash, allow_nil: false }, hash: { org_name: { data_type: { required: true, rules: String } }, project: { data_type: { required: true, rules: String } }}
    end
    with_options if: -> { application_type == SUPPORTED_APPLICATION_TYPES[0] } do
      validates :application_config, required: true, data_type: { rules: Hash, allow_nil: false }, hash: { org_name: { data_type: { required: true, rules: String } }, repo: { data_type: { required: true, rules: String } }}
    end
    with_options if: -> { application_type == SUPPORTED_APPLICATION_TYPES[2] } do
      validates :application_config, required: true, data_type: { rules: Hash, allow_nil: false }, hash: { host_name: { data_type: { required: true, rules: String } }}
    end
  end
end
