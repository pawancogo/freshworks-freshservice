# frozen_string_literal: true
module AuditLog
  module Transformers
    class Account < AuditLog::Transformers::ModuleTransformer
      CREATE_PROPERTIES_HASH = {
        'name' => :name,
        'first_name' => :admin_first_name,
        'last_name' => :admin_last_name,
        'email' => :admin_email,
        'phone' => :admin_phone,
        'full_domain' => :full_domain,
        'invoice_emails' => :invoice_emails
      }.freeze
      # IGNORE_KEYS = Set.new(%w[time_zone ssl_enabled helpdesk_name session_timeout]).freeze
      IGNORE_KEYS = Set.new(%w[]).freeze

      def humanize_create(humanized_changes)
        super
        CREATE_PROPERTIES_HASH.each do |key, value|
          attribute_name = module_level_translation(key)
          attribute_val = @properties[value]
          next if attribute_val.blank?
          humanized_changes << Array.wrap(t('set_attribute', {attribute_name: attribute_name, attribute_val: attribute_val}))
        end
      end

      def humanize_update(humanized_changes, changes)
        (changes || {}).map do |attribute, state_change|
          attribute = attribute.to_s
          next unless should_process?(attribute, state_change)
          previous_val = get_value_or_default(state_change[0])
          new_val = get_value_or_default(state_change[1])
          attribute_name = module_level_translation(attribute)
          humanized_changes << Array.wrap( t('update', {field: attribute_name, previous_val: previous_val, new_val: new_val }))
        end
        humanized_changes.unshift( Array.wrap(t('updation', { module_name: @module_name, name: @name })) ) if humanized_changes.length > 1
      end

      private

      def should_process?(attribute, state_change)
        return false unless super
        attribute = attribute.downcase
        return false if IGNORE_KEYS.include?(attribute)
        true
      end
    end
  end
end
