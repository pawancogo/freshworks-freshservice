module FsRabbitMq::Publisher
  
  include FsRabbitMq::Utils
  include FsRabbitMq::Constants
  
  def self.included(base)
    model_name = FsRabbitMq::Utils.get_module_name("#{base}")
    orig_model_name = model_name
    model_name = MODEL_NAME_TWEAK.fetch(model_name,model_name)
    actions_to_publish = CRUD_NAMES_BY_KEY[MODELS_ACTIONS_TO_PUBLISH[model_name]]
    # include the subscribers for the model
    FsRabbitMq::Keys.const_get("#{model_name.upcase}_SUBSCRIBERS").each { |subscriber|
      base.class_eval {
        eval("include FsRabbitMq::Subscribers::Itil::#{model_name.pluralize.camelize}::#{subscriber.camelize}")
      
      }
    }
     
     
    CRUD.each do |publish_action|
  
      if actions_to_publish.include?(publish_action)
        method_name = "publish_#{publish_action}_#{model_name}_to_rabbitmq"
        base.class_eval do
          after_commit :"#{method_name}", on: :"#{publish_action}" unless (orig_model_name.eql? "contract_renewal" and publish_action.eql?("destroy"))
          define_method(method_name) { 
            if Thread.current[:scanned]
              Thread.current[:etl_action] = publish_action
            else
              publish_action = "update" if orig_model_name == "contract_renewal"
              publish_to_rabbitmq(model_name, "update", {:deleted => true}) if (["contract"].include?(model_name) and publish_action.eql?("destroy")) 
              publish_to_rabbitmq(model_name, publish_action) 
            end
          }
        end
      end
    end
    

  end # end of self.included
end