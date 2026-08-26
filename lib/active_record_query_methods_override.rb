# frozen_string_literal: true
module ActiveRecordQueryMethodsOverride
  include ActiveRecordMethodsLogger

  def exec_queries
    log_caller_info(class_name: name, ar_type: :read) rescue nil
    super
  end
end
