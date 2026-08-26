# frozen_string_literal: true
module Software::Error
  extend ActiveSupport::Concern

  class SaasProcessorError < StandardError
    # use this error class to rescue and log known errors in Saas Processors that do not need retry
  end

  def build_custom_errors(item = @item, merge_item_error_options = false)
    build_errors(item.errors, build_options(item, merge_item_error_options) || {})
  end

  def build_errors(errs, meta = {})
    @errors = ((@errors || []) << ErrorHelper.format_error(errs, meta)).flatten
  end

  def build_options(item, merge_item_error_options)
    options = set_custom_errors(item) # this will set @error_options if necessary.

    # Remove raw errors from model if remove option specified
    Array.wrap(options.delete(:remove)).each { |field| item.errors.delete(field) } if options

    return options unless merge_item_error_options && item.error_options
    # Rename keys in error_options if error_options_mappings exists
    ErrorHelper.rename_keys(error_options_mappings, item.error_options)
    (options || {}).merge!(item.error_options)
  end

  def build_error_response(item_errors = nil)
    build_errors(item_errors) unless item_errors.nil?
    error_response = @errors.each_with_object([]) do |error, result|
      h = { field: error.field, message: error.message, code: error.code }
      result << h
    end
    @errors = nil # to avoid aggregation of other instance's errors
    error_response
  end
end
