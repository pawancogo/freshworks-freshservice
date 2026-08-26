# frozen_string_literal: true
module AuditLog
  module Transformers
    class Department < AuditLog::Transformers::ModuleTransformer
      def initialize(entry, options = {})
        super
        @module_name = 'Company' if ::Account.current.msp_enabled?
        @department_field_name_to_label_hash = {}
        create_department_field_hash
      end

      def humanize_create(humanized_changes)
        super
        description = @properties[:description]
        domains = @properties[:domains]
        head_name = @properties[:head_name]
        prime_user_name = @properties[:prime_user_name]
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: 'Description', attribute_val: ""}) ) unless description.nil?
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: 'Domains', attribute_val: domains}) ) unless domains.nil?
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: "#{@module_name} Head", attribute_val: head_name}) ) unless head_name.nil?
        humanized_changes << Array.wrap( t('set_attribute', {attribute_name: 'Prime User', attribute_val: prime_user_name}) ) unless prime_user_name.nil?
        process_custom_fields(humanized_changes, @entry.dig(:content, :changes, :custom_fields), TransformerConstants::ACTION_CREATE)
      end

      def humanize_update(humanized_changes, changes)
        super
        head_changes = changes[:head_id]
        prime_user_changes = changes[:prime_user_id]
        process_head_changes(head_changes, humanized_changes) if head_changes
        process_prime_user_changes(prime_user_changes, humanized_changes) if prime_user_changes
        process_custom_fields(humanized_changes, @entry.dig(:content, :changes, :custom_fields), TransformerConstants::ACTION_UPDATE)
      end

      private

      def get_field_name
        ::Account.current.msp_enabled? ? 'Company Head' : 'Department Head'
      end

      def process_head_changes(head_changes, humanized_changes)
        old_head_id = head_changes[0]
        new_head_id = head_changes[1]
        old_head_name = get_user_name(old_head_id)
        new_head_name = get_user_name(new_head_id)
        field_name = get_field_name
        humanized_changes << Array.wrap( t('update', {field: field_name, previous_val: old_head_name, new_val: new_head_name}) )
      end

      def process_prime_user_changes(prime_user_changes, humanized_changes)
        old_prime_user_id = prime_user_changes[0]
        new_prime_user_id = prime_user_changes[1]
        old_prime_user_name = get_user_name(old_prime_user_id)
        new_prime_user_name = get_user_name(new_prime_user_id)
        humanized_changes << Array.wrap( t('update', {field: 'Prime User', previous_val: old_prime_user_name, new_val: new_prime_user_name}) )
      end

      def create_department_field_hash
        ::Account.current.department_form_from_cache.active_fields.each do |dep_field|
          @department_field_name_to_label_hash[dep_field.column_name] = dep_field.label
        end
      end

      def parse_date(date_str)
        return if date_str.nil?
        date_str.split("T").first
      end

      def process_custom_fields(humanized_changes, state_change, action)
        return if state_change.nil?
        state_change.each do |change_hash|
          process_change_hash(humanized_changes, change_hash, action)
        end
      end

      def process_change_hash(humanized_changes, change_hash, action)
        field_name = change_hash[:name]
        value = change_hash[:value]
        value = value.map { |date_str| parse_date(date_str) }  if field_name.starts_with?('cf_date')
        field_label = @department_field_name_to_label_hash[field_name] || field_name
        new_val = value[1].nil? ? TransformerConstants::NONE : value[1]
        old_val = value[0]
        process_action(humanized_changes, action, field_label, old_val, new_val)
      end

      def process_action(humanized_changes, action, field_label, old_val, new_val)
        if action == TransformerConstants::ACTION_CREATE
          humanized_changes << Array.wrap( t('set_attribute', {attribute_name: field_label, attribute_val: new_val}) )
        elsif action == TransformerConstants::ACTION_UPDATE
          old_val = old_val.nil? ? TransformerConstants::NONE : old_val
          humanized_changes << Array.wrap( t('update', {field: field_label, previous_val: old_val, new_val: new_val}) )
        end
      end
    end
  end
end
