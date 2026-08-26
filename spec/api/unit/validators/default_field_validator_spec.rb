require 'spec_helper'

RSpec.describe DefaultFieldValidator do
  class DefaultFieldTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:source, :status, :priority, :type, :group_id, :responder_id, :product_id, :subject, :description, :description_html, :email, :phone, :mobile, :client_manager, :company_id, :tags, :address, :job_title, :twitter_id, :language, :time_zone, :domains, :note, :allow_string_param, :attribute1)
    validates(:source, :status, :priority, :type, :group_id, :responder_id, :product_id, :subject, :description, :email, :phone, :mobile, :client_manager, :company_id, :tags, :address, :job_title, :twitter_id, :language, :time_zone, :domains, :note, :default_field => ({ :required_fields => DefaultFieldValidatorTestHelper.required_fields, :field_validations => DefaultFieldValidatorTestHelper.default_field_validations }))
    validates(:attribute1, :default_field => ({ :required_fields => ([]), :field_validations => ({}) }))
    def initialize(params = {}, allow_string_param = false)
      super
      params.each { |key, value| send("#{key}=", value) if respond_to?("#{key}=") }
      @allow_string_param = allow_string_param
    end
  end
  class DefaultFieldInvalidValidatorTest
    include(ActiveModel::Validations)
    attr_accessor(:error_options, :allow_string_param, :attribute1)
    def initialize(params = {}, allow_string_param = false)
      super
      params.each { |key, value| send("#{key}=", value) if respond_to?("#{key}=") }
      @allow_string_param = allow_string_param
    end
    validates(:attribute1, :default_field => ({ :required_fields => ([DefaultFieldValidatorTestHelper.new(:name => "attribute1")]), :field_validations => ({ :attribute1 => ({ :data_time => ({ :allow_nil => false }) }) }) }))
  end
end
