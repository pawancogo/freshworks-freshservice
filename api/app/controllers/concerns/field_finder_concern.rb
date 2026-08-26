# frozen_string_literal: true
module FieldFinderConcern
  extend ActiveSupport::Concern

  included do
    skip_before_action :before_load_object, :load_object, :after_load_object
    before_action :sanitize_params, :validate_params
  end

  def render_choices(module_klass)
    @response_data = module_klass.new(params).find
    render "/response"
  end

  private

  def sanitize_params
    params.slice!(*(CommonConstants::ALLOWED_FINDER_PARAMS))
    params.each{|key,value| params[key] = value.to_i unless CommonConstants::STRING_FINDER_PARAMS.include? key.to_sym}
  end

  def validate_params
    #included controllers need to implement the logic
  end
  
  module ClassMethods
    def category_field
      FieldFinder::CategoryFinder
    end
  end

  def self.included(base)
    base.extend ClassMethods
  end

end