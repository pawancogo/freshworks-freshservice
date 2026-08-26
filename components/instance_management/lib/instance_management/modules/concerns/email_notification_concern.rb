# frozen_string_literal: true

module InstanceManagement
  module Modules
    module Concerns
      module EmailNotificationConcern
        extend ActiveSupport::Concern

        def scoper
          records_email_notifications
        end

        def export(model)
          agent_notification = model.is_a?(DynamicNotificationTemplate) ? model.category.eql?(DynamicNotificationTemplate::CATEGORIES[:agent]) : model.a_notification
          # To handle agent notification notify agent sync scenario
          model = scoper_email_notifications.find_by(notification_type: model.notification_type) if model.id.nil?
          EmailNotificationBlueprint.render_as_hash(model, { view: :config_export, agent_notification: agent_notification } )
        end

        def import(record, api_name, model_hash, import_options = {})
          parsed_api_name = parse_api_name(api_name)
          record = scoper_email_notifications.find_or_initialize_by(notification_type: notification_type(parsed_api_name)) if record&.id.nil?
          validate_language(parsed_api_name, model_hash)
          key = agent_notification?(parsed_api_name) ? 'agent' : 'requester'
          if default_language?(parsed_api_name) # to handle default notification template configuration
            attributes = {
              "#{key}_notification": model_hash[:notification_toggle],
              "#{key}_subject_template": model_hash[:subject],
              "#{key}_template": process_description(model_hash),
              options: model_hash[:options]
            }
            if key.eql?('agent')
              record.set_agent_notification
              # to handle notify agents sync scenario
              email_notification_agents(model_hash.delete(:agents), attributes) if model_hash[:agents]
            end
            attributes[:notification_settings_attributes] = model_hash.delete(:notification_settings) if model_hash[:notification_settings]
            record.assign_attributes(attributes)
            record.save
          else # to handle dynamic notification template configuration
            d_model = record.is_a?(DynamicNotificationTemplate) ? record : record.dynamic_notification_templates.find_or_initialize_by(category: DynamicNotificationTemplate::CATEGORIES["#{key}".to_sym], language: language_code(parsed_api_name))
            d_model.assign_attributes(
              {
                subject: model_hash[:subject],
                description: process_description(model_hash),
                outdated: model_hash[:outdated]
              }
            )
            d_model.save
            record = d_model.email_notification
            record.update({"#{key}_notification": model_hash[:notification_toggle]})
          end
          import_result(:completed, record)
        end

        def find_configs_by_api_names(api_names)
          api_names = [api_names] if api_names.is_a?(String)
          notification_types = api_names.map { |api_name| notification_type(parse_api_name(api_name)) }.uniq
          email_notification = scoper_email_notifications.where(notification_type: notification_types).index_by(&:token)
          # Logic to iterate and populate agent export info
          api_names.each_with_object({}) do |api_name, result|
            parsed_api_name = parse_api_name(api_name)
            model = email_notification[notification_token(parsed_api_name)]
            next unless model
            d_model, cloned_model = find_dynamic_notfication_template_model(model, parsed_api_name)
            result[api_name] = d_model || cloned_model || model
          end
        end

        def configuration_label(config)
          api_name = parse_api_name(config.entity_api_name)
          language = default_language?(api_name) ? primary_language : fetch_language(api_name)
          "#{I18n.t("itil.#{module_name}.#{instance_config_label(config)}", locale: current_user_language)} (#{language[0, 2].capitalize}) - #{notification_visibility_value(api_name)}"
        end

        def batch_populate_configurations(records)
          Itil::EmailNotification.safe_send(:bulk_populate_configuration, records)
        end

        def find_config_by_api_name(api_name, workspace = Workspace.current)
          scoper_email_notifications.find_by(notification_type: notification_type(parse_api_name(api_name)))
        end

        def populate_all_configuration
          batch_populate_configurations(records_email_notifications)
        end

        private

        def scoper_email_notifications
          Workspace.current.email_notifications
        end

        def module_scoper
          scoper_email_notifications.send("#{module_name}_notifications")
        end

        def module_name_url
          module_name
        end

        def process_description(model_hash)
          description = model_hash[:description]
          inline_images = model_hash[:inline_images]
          return description if inline_images.blank?
          update_inline_image_references(inline_images, description)
        end

        def update_inline_image_references(inline_images, description)
          inline_images.each do |key, att_attrs|
            attachment_id = att_attrs.delete(:id)
            target_url = fetch_attachment(attachment_id, att_attrs)
            description.gsub!(key.to_s, target_url) if target_url.present?
          end
          description
        end

        def fetch_attachment(attachment_id, att_attrs)
          redis_key = ::Itil::RedisKeys::IM_INLINE_IMAGE_ATTACHMENT_KEY % { account_id: Account.current.id, source_attachment_id: attachment_id }
          redis_value = BaseRedis.get_key(redis_key)
          if redis_value.nil?
            att = Account.current.attachments.create(att_attrs)
            BaseRedis.set_key_and_expiry(redis_key, att.id, 1.day.seconds.to_i) if att
          else
            att = Account.current.attachments.find_by(id: redis_value.to_i)
          end
          att.inline_url if att
        end

        def records_email_notifications
          module_scoper.each_with_object([]) do |model, result|
            next unless model.visible_configuration?
            notification_type = EmailNotification::VISIBILITY_BY_KEY[model.notification_type]
            if notification_type.eql?(EmailNotification::VISIBILITY[:AGENT_AND_REQUESTER])
              cloned_model = model.dup
              cloned_model.set_agent_notification
              result << cloned_model # to handle agent notification
            elsif [EmailNotification::VISIBILITY[:AGENT_ONLY], EmailNotification::VISIBILITY[:WORKSPACE_NOTIFICATION]].include?(notification_type)
              model.set_agent_notification
            end
            result << model
          end
        end

        def construct_hyperlink(model)
          if model.is_a?(DynamicNotificationTemplate)
            model.email_notification.a_notification = model.category.eql?(DynamicNotificationTemplate::CATEGORIES[:agent])
            parsed_api_name = parse_api_name(model.email_notification.api_name)
            id = model.email_notification.id
            workspace_id = model.email_notification.workspace_id
            language = DynamicNotificationTemplate::LANGUAGE_MAP_KEY[model.language]
          else
            parsed_api_name = parse_api_name(model.api_name)
            id = model.configuration_id
            workspace_id = model.workspace_id
          end
          "/ws/#{workspace_id}/admin/email_notifications/#{id}/edit/#{visibility_type(visibility(parsed_api_name))}?notification_type=#{module_name_url}##{language}"
        end

        def find_model_instance(model_class, config, workspace_id)
          if config.class.name.eql?('InstanceManagement::ConfigSetItem')
            return unless config.configuration&.visible
          else
            return unless config.visible
          end
          parsed_api_name = parse_api_name(config.entity_api_name)
          model = model_class.find_by({ notification_type: notification_type(parsed_api_name), workspace_id: workspace_id })
          return unless model
          d_model, cloned_model = find_dynamic_notfication_template_model(model, parsed_api_name)
          d_model || cloned_model || model
        end

        def find_dynamic_notfication_template_model(model, api_name)
          unless default_language?(api_name)
            category = agent_notification?(api_name) ? DynamicNotificationTemplate::CATEGORIES[:agent] : DynamicNotificationTemplate::CATEGORIES[:requester]
            d_model = model.dynamic_notification_templates.find_by(category: category, language: language_code(api_name))
          end
          if !d_model && agent_notification?(api_name)
            if [EmailNotification::VISIBILITY[:AGENT_ONLY], EmailNotification::VISIBILITY[:WORKSPACE_NOTIFICATION]].include?(EmailNotification::VISIBILITY_BY_KEY[model.notification_type])
              model.set_agent_notification
            else
              cloned_model = model.dup
              cloned_model.set_agent_notification
            end
          end
          [d_model, cloned_model]
        end

        def fallback_url(workspace_id)
          "/ws/#{workspace_id}/admin/email_notifications"
        end

        def visibility_type(visibility)
          return 'agent_template' if  %w(agent_only workspace_notification).include?(visibility)
          return 'requester_template' if visibility.eql?('requester_only')
          return 'reply_template' if visibility.eql?('reply_template')
          'cc_notifications'
        end

        def primary_language
          Account.current.main_portal.language
        end

        def notification_type(api_name)
          EmailNotification::TOKEN_BY_VALUE[notification_token(api_name)]
        end

        def notification_token(api_name)
          api_name[EmailNotification::INSTANCE_CONFIG_API_NAME[:NOTIFICATION_TYPE]].to_sym
        end

        def visibility(api_name)
          api_name[EmailNotification::INSTANCE_CONFIG_API_NAME[:VISIBILITY]]
        end

        def fetch_language(api_name)
          api_name[EmailNotification::INSTANCE_CONFIG_API_NAME[:LANGUAGE]]
        end

        # notification_token::visibility::language
        # user_activation_email::agent_only::en
        def parse_api_name(api_name)
          api_name.split('::')
        end

        def agent_notification?(api_name)
          visibility_key = visibility(api_name)
          return false if %w(cc_notification reply_template).include?(visibility_key)
          !visibility_key.eql?('requester_only')
        end

        def validate_language(api_name, model_hash)
          if default_language?(api_name)
            return if model_hash[:language].eql?(primary_language)
            raise InstanceManagement::Exceptions::ImportValidationException.new('Default languages differ between Source and Target Instance. Please ensure consistency before syncing.')
          end
          return if Account.current.supported_languages.include?(fetch_language(api_name))
          raise InstanceManagement::Exceptions::ImportValidationException.new('This language does not exist in the target instance. It needs to be added before sync.')
        end

        def default_language?(api_name)
          fetch_language(api_name).eql?('default')
        end

        def language_code(api_name)
          DynamicNotificationTemplate::LANGUAGE_MAP[fetch_language(api_name).to_sym]
        end

        def notification_visibility_value(api_name)
          key = visibility(api_name)
          key = 'cc_or_share_notification' if %w(ticket change).include?(module_name) && key.eql?('cc_notification')
          I18n.t("email_notification.module_type.#{key.downcase}", locale: current_user_language)
        end

        def current_user_language
          User.current&.language || I18n.default_locale
        end

        def instance_config_label(config)
          config.title
        end

        def email_notification_agents(agent_ids, attributes)
          agent_ids.map! { |api_name| resolve(:UserConfiguration, api_name, save_partially_completed: true) }.compact
          attributes[:agent_ids] = agent_ids
        end
      end
    end
  end
end
