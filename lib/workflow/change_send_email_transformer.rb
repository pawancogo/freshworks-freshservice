# frozen_string_literal: true

module Workflow
  class ChangeSendEmailTransformer < Workflow::BaseSendEmailTransformer
    # overridden
    def presentable_format
      response_data = super
      module_response = { cab_info: fetch_cab_data.values }
      response_data[:init_data].merge!(module_response)
      response_data
    end

    # overridden
    def initialize_email_options
      if !act_hash[:email_to].is_a?(Hash)
        @user_ids = act_hash[:email_to].split(',')
      else
        Workflow::BaseSendEmailTransformer.email_options.each do |type|
          @user_ids |= act_hash.dig(type, 'user').to_a
          @cab_ids |= act_hash.dig(type, 'cab').to_a
          @rg_ids |= act_hash.dig(type, 'rg_list').to_a
          @ag_ids |= act_hash.dig(type, 'ag_list').to_a
          handle_user_lookup_data(type) if lookup_data?(type)
        end
      end
      @receipients = Array(@user_ids).each_with_object([]) { |usr_id, arr| arr << usr_id.to_i if usr_id.to_i > 0 }
    end

    # overridden
    def query_data
      super
      fetch_cab_data
    end

    # overridden
    def fetch_user_data_by_type(type, response_data)
      response_data = super(type, response_data)
      fetch_user_lookup_data_by_type(type, response_data)
    end

    def fetch_cab_data
      @cabs ||= current_account.cabs.where(id: cab_ids).collect { |cab| { id: cab.id, name: cab.name, email: cab.agents.collect(&:email) } }.index_by { |hsh| hsh[:id] }
    end

    # overridden
    def fetch_data_by_type(type, response_data: format_response_data)
      fetch_cab_data_by_type(type, response_data)
      super(type, response_data: response_data)
    end

    def fetch_cab_data_by_type(type, response_data)
      return unless act_hash[type].is_a?(Hash)
      act_hash.dig(type, 'cab').to_a.each_with_object(response_data) do |cab_id, hsh|
        cab_id = cab_id.to_i
        next if fetch_cab_data[cab_id].blank?
        hsh[:email_ids] << fetch_cab_data[cab_id][:email]
        hsh[:meta_data][:cabs] << fetch_cab_data[cab_id]
      end
    end

    def resolve_service_owners(resolved_data)
      @service_owners ||= begin
        act_on.config_service_items.includes(:agent).each_with_object(Set.new) do |item, result|
          next unless item.agent
          agent = item.agent
          result.add(agent.email)
          resolved_data[:meta_data][:users] << { id: agent.id, name: agent.name, email: agent.email }
        end
      end
      resolved_data[:email_ids].push(*@service_owners)
    end

    # overridden
    def lookup_data?(type)
      !presentable_format? && (act_hash.dig(:lookup_data).present? || (act_hash[type].is_a?(Hash) && act_hash.dig(type, 'lookup_data').present?))
    end
  end
end
