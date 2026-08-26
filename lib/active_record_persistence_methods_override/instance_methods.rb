# frozen_string_literal: true
module ActiveRecordPersistenceMethodsOverride
  module InstanceMethods
    include ActiveRecordMethodsLogger

    def _update_record(*args)
      log_caller_info(class_name: self.class.name, ar_type: :update) rescue nil unless prod_env?
      super
    end

    def _create_record(*args)
      log_caller_info(class_name: self.class.name, ar_type: :create) rescue nil unless prod_env?
      super
    end

    def destroy(*args)
      log_caller_info(class_name: self.class.name, ar_type: :delete) rescue nil unless prod_env?
      super
    end

    def destroy!(*args)
      log_caller_info(class_name: self.class.name, ar_type: :delete) rescue nil unless prod_env?
      super
    end
  end
end
