# frozen_string_literal: true
module ActiveRecordPersistenceMethodsOverride
  module KlassMethods
    include ActiveRecordMethodsLogger

    def update_all(*args)
      log_caller_info(class_name: name, ar_type: :update) rescue nil
      super
    end

    def delete_all(*args)
      log_caller_info(class_name: name, ar_type: :delete) rescue nil
      super
    end
  end
end
