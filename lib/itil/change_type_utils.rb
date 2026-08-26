# frozen_string_literal: true
module Itil::ChangeTypeUtils

  def self.change_type_list_for_admin(account = Account.current, t_flag = false)
    change_types = account.change_fields_from_cache.detect { |f| f.name == "change_type" }&.get_options
    change_types = Itil::ChangeConstants.change_type_details unless change_types.present?
    change_types.each do |item|
      item[:value] = t_flag ? CustomTranslate.label(item[:value]) : item[:value]
      item[:name] = item[:value]
    end
  end

  def self.change_type_name(change_type)
    change_type_list_for_admin.detect{|type| type[:option_id] == change_type}[:value]
  end

  def self.type_color_code(type_name)
    id = change_type_list_for_admin.detect{|item| item[:value] == type_name}[:option_id]
    Itil::ChangeConstants::ALL_TYPES_COLOR_CODE_HASH[id]
  end

  def self.change_type_list_name
    enabled_change_types(nil, Account.current).map{|m| [m[:option_id], m[:value]]}
  end

  def self.api_change_type_list(unescape_html = false, private_api = false)
    (private_api ? all_change_types : enabled_change_types).map do |type|
      type_hash = { id: type[:option_id], value: unescape_html ? CGI.unescapeHTML(type[:value]) : type[:value] }
      type_hash[:visible] = type[:enabled] if private_api
      type_hash
    end
  end

  def self.all_type_hash
    {}.tap{|h| change_type_list_for_admin.map{|m| h[m[:option_id]] = m[:value]}}
  end

  def self.type_list(item=nil)
    enabled_change_types(item).map{|m| [m[:value], m[:option_id]]}
  end

  def self.enabled_change_types(item = nil, account = Account.current)
    all_change_types.select { |m| m[:enabled] || item&.change_type == m[:option_id] }
  end

  def self.all_change_types(account = Account.current)
    change_type_list_for_admin(account, true)
  end

  def self.enabled_type_ids(account = Account.current)
    enabled_change_types(nil, account).map{|m| m[:option_id]}
  end

  def self.disabled_type_ids(account = Account.current)
    change_type_list_for_admin(account).map{|m| m[:option_id] unless m[:enabled]}.compact
  end

  def self.change_types_for_filter(account = Account.current)
    change_types = account.change_fields_from_cache.detect{|f| f.name == "change_type"}.get_options
    change_types = Itil::ChangeConstants.types_hash unless change_types
    change_types.map{|h| [h[:option_id], h[:value]]}
  end
end
