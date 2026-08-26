module Sandbox::Handler::CallbackHandler
  
  include Sandbox::Constants
  include Sandbox::Utils

  CALLBACKS_HANDLER_CLASSES.each do |handler_class|
    define_method "handle_sync_for_#{handler_class}" do |mod, model_data, extensions, dependent_data, import_mapper_info, &block|
      klass = Sandbox::Callback.const_get("#{handler_class.camelize}Handler").new(model_data, dependent_data, import_mapper_info)
      klass.instance_variable_set(:@mod, mod)
      klass.perform_pre_sync_callbacks
      block.call mod, model_data, extensions
      klass.perform_post_sync_callbacks
    end
  end

  def method_missing(method, *args, &block)
    # Some modules dont need callbacks hence added ing method missing
  end
end