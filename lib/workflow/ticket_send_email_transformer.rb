# frozen_string_literal: true

module Workflow
  class TicketSendEmailTransformer < Workflow::BaseSendEmailTransformer
    # overridden
    def initialize_email_options
      if !act_hash[:email_to].is_a?(Hash)
        @user_ids = act_hash[:email_to].split(',')
      else
        Workflow::BaseSendEmailTransformer.email_options.each do |type|
          @user_ids |= act_hash.dig(type, 'user').to_a
          @rg_ids |= act_hash.dig(type, 'rg_list').to_a
          @ag_ids |= act_hash.dig(type, 'ag_list').to_a
          handle_user_lookup_data(type) if lookup_data?(type)
          handle_sr_lookup_data(type) if sr_lookup_data?(type)
        end
      end
      @receipients = Array(@user_ids).each_with_object([]) { |usr_id, arr| arr << usr_id.to_i if usr_id.to_i > 0 }
    end

    # overridden
    def fetch_user_data_by_type(type, response_data)
      response_data = super(type, response_data)
      fetch_user_lookup_data_by_type(type, response_data)
      fetch_sr_user_lookup_data_by_type(type, response_data)
    end

    def fetch_sr_user_lookup_data_by_type(type, response_data)
      resolved_sr_lookup_data(type).each do |user_id|
        user_meta = fetch_users[user_id.to_i]
        next if user_meta.blank?
        response_data[:email_ids] << user_meta[:email]
        response_data[:meta_data][:users] << user_meta
      end
    end

    def resolved_sr_lookup_data(email_type)
      return [] unless act_hash[email_type].is_a?(Hash) && act_hash.dig(email_type).present?
      act_hash.dig(email_type, 'resolved_sr_lookup_fields')
    end

    # overridden
    def lookup_data?(type)
      !presentable_format? && (act_hash.dig(:lookup_data).present? || (act_hash[type].is_a?(Hash) && act_hash.dig(type, 'lookup_data').present?))
    end

    def sr_lookup_data?(type)
      !presentable_format? && act_on.is_a?(Helpdesk::Ticket) && act_on.service_request? && (act_hash[type].is_a?(Hash) && act_hash.dig(type, 'sr_lookup_fields').present?)
    end

    def handle_sr_lookup_data(type)
      lookup_fields = act_hash[type].present? ? act_hash[type]['sr_lookup_fields'] : act_hash[:sr_lookup_fields]
      requested_items = act_on.requested_catalog_items.includes(:item).where(item_id: lookup_fields.keys).index_by(&:item_id)
      lookup_fields.each do |item_id, fields|
        req_item = requested_items[item_id.to_i]
        next if req_item.blank?
        value_hash = req_item.lookup_ids_hash
        fields.each do |field|
          @user_ids << value_hash[field['value']] if value_hash[field['value']].present?
          @user_ids.delete(field['value'])
          act_hash[type]['resolved_sr_lookup_fields'] ||= []
          act_hash[type]['resolved_sr_lookup_fields'].concat(Array(value_hash[field['value']]))
        end
      end
      @user_ids.flatten!
    end

    def resolve_ticket_cc(resolved_data)
      @ticket_cc ||= resolve_cc_users(Va::Action::TKT_CC_USERS)
      return if @ticket_cc.blank?
      resolved_data[:email_ids] << @ticket_cc
      resolved_data[:meta_data][:cc_emails][:tkt_cc] = @ticket_cc
    end

    def resolve_reply_cc(resolved_data)
      @reply_cc ||= resolve_cc_users(Va::Action::REPLY_CC_USERS)
      return if @reply_cc.blank?
      resolved_data[:email_ids] << @reply_cc
      resolved_data[:meta_data][:cc_emails][:reply_cc] = @reply_cc
    end

    def resolve_cc_emails(resolved_data)
      @cc_users ||= resolve_cc_users(Va::Action::ALL_CC_USERS)
      return if @cc_users.blank?
      resolved_data[:email_ids] << @cc_users
      resolved_data[:meta_data][:cc_emails][:cc_emails] = @cc_users
    end

    def resolve_cc_users(user_id)
      @white_listed_cc_users ||= { tkt_cc: [], reply_cc: [], cc_emails: [] }
      cc_email_hsh = act_on.cc_email
      return if cc_email_hsh.blank?
      @resolved_cc_uses ||= begin
        cc_email_hsh.each_with_object({}) do |(key, values), hsh|
          values.each do |value|
            cc_user_email = parse_email(value)[:email]&.downcase
            next if cc_user_email.blank? || ignorable_emails.include?(cc_user_email)
            hsh[key] ||= []
            hsh[key] << cc_user_email
            @white_listed_cc_users[Va::Action::CC_MAPPING[user_id]] << value
          end
        end
      end
      @resolved_cc_uses[Va::Action::CC_MAPPING[user_id]]
    end
  end
end
