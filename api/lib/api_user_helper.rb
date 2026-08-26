class ApiUserHelper
  class << self
    def avatar_extension_valid?(avatar)
      ext = File.extname(avatar.original_filename).downcase
      [ContactConstants::AVATAR_EXT.include?(ext), ext]
    end

    def agent_limit_reached?(occasional = false)
      return false if occasional
      agent_limit = Account.current.subscription.agent_limit
      [Account.current.check_agent_limit(agent_limit), agent_limit]
    end

    def business_agent_limit_reached?
      allowed_quantity = Account.current.subscribed_business_agent_licenses
      Account.current.agent_limit_reached?(allowed_quantity, 'business_agent')
    end

    def contact_cf_query_name(cfname)
      cfname.start_with?('cf_') ? cfname[3..-1] : cfname
    end

    def choice_encode_single_quote(ch_value)
      ch_value.map! { |val| val.gsub(/'/, '%27') }
    end
  end
end
