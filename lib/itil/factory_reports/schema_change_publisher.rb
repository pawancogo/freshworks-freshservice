module Itil::FactoryReports::SchemaChangePublisher
  def self.included(base)
    base.class_eval do
      after_commit :publish_schema_changes_to_factory_reports
    end
    base.send :include, InstanceMethods
  end

  module InstanceMethods
    
    include FsRabbitMq::Utils
    include Itil::FactoryReports::Transform::Constants

    def publish_schema_changes_to_factory_reports
      publish_action =  model_action
      publish_params = nil
      if is_valid_change?(publish_action)
        publish_params = get_params(publish_action)
      elsif (is_explicit_destroy_module? and self.destroyed? and @model_changes.blank?)
        publish_params = get_params("destroy")   
      end
      send_message(publish_params) if publish_params.present?
    end
    
    def get_params publish_action
      {
          :account_id                => self.account_id,
          :object                    => get_module_name,
          :uuid                      => self.event_uuid,
          :action_epoch              => Time.zone.now.to_f,
          :factory_report_properties => {
              :account_id        => self.account_id,
              :module_name       => get_module_name,
              :item_object_id    => self.id,
              :name              => self.name,
              :parent_id         => get_parent_id,
              :field_type        => get_field_type,
              :klass_name        => self.class.name,
              :publish_action    => publish_action,
              :action_epoch      => Time.zone.now.to_f,
              :model_changes     => @model_changes
              }
      }
    end

    def is_valid_change? publish_action
      (!publish_action.eql?(:invalid)) and ((@model_changes.keys & valid_keys_to_publish).any?)
    end

    def valid_keys_to_publish
      [:account_id,:name,:label,:field_type,:ticket_field_id,:deleted].freeze
    end

    def model_action
      action = :invalid
      return action if !@model_changes.present?
      if @model_changes[:account_id]
        action = :create
      elsif @model_changes[:deleted]
        if @model_changes[:deleted][1] == true
          action = :destroy
        else
          action = :create
        end
      else
        action = :update
      end
      action
    end

    def get_module_name
      CUSTOM_FIELD_MODULE_IDENTIFIERS[self.class.name]
    end
    
    def get_field_type
      EXPLICIT_NESTED_FIELD_FEATURES.include?(self.class.name) ? NESTED_FIELD_BY_FIELD_TYPE[self.class.name] : self.field_type
    end

    def is_explicit_destroy_module?
      EXPLICIT_DESTROY_IDENTIFIERS.include?(self.class.name)
    end

    def get_parent_id
      EXPLICIT_NESTED_FIELD_FEATURES.include?(self.class.name) ? self.send(NESTED_FIELD_BY_ITEM_ID[self.class.name]) : nil
    end
  end

end