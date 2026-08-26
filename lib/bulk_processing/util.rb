# frozen_string_literal: true
module BulkProcessing
  module Util
    extend self

    DEFAULT_BATCH_SIZE = 500

    def find_batch_size(batch_size)
      batch_size = batch_size.to_i
      (batch_size.zero? || batch_size >= DEFAULT_BATCH_SIZE) ? DEFAULT_BATCH_SIZE : batch_size
    end

    def find_class_of_relation(actual_class, default_class)
      actual_class ? get_constantized_class(actual_class) : get_constantized_class(default_class)
    end

    def get_whitelisted_options(options = {})
      options.slice(:exec_method_name, :exec_method_relation, :select, :args, :with_delay, :start_id, :exec_method_class, :progress_flag)
    end

    def construct_select_columns(actual_select, default_select)
      actual_select || default_select
    end

    def construct_exec_methods(exec_method_name, class_of_relation, args = nil)
      exec_method_name ? fetch_exec_methods(exec_method_name, class_of_relation, args) : nil
    end

    def exec_method_relation_exists?(exec_method_relation, current_class)
      exec_method_relation && current_class.public_method_defined?(exec_method_relation)
    end

    private

    # Function returns as { 'method_1' => 'method_1_params','method_2' => 'method_2_params' }
    def fetch_exec_methods(exec_method_name, class_of_relation, params = nil)
      method_with_params = {}
      if exec_method_name.is_a?(Hash)
        exec_method_name.each_key do |method_name|
          method_with_params[method_name] = exec_method_name[method_name] if method_exists?(class_of_relation, method_name)
        end
      else
        method_with_params[exec_method_name] = params if method_exists?(class_of_relation, exec_method_name)
      end
      method_with_params
    end

    def method_exists?(class_of_relation, method_name)
      class_of_relation.public_method_defined?(method_name) || class_of_relation.private_method_defined?(method_name)
    end

    def get_constantized_class(class_value)
      class_value.is_a?(String) ? class_value.constantize : class_value
    end
  end
end
