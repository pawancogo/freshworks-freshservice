# frozen_string_literal: true
module Integrations
  module Mapper
  class DbHandler
  include Integrations::AppsUtil

  def fetch(data, config)
    fetch = config.clone
    entity_type = fetch[:entity]
    fetch_using = fetch[:using]
    replace_liquid_values(fetch_using, data)
    Rails.logger.debug "DbHandler:: account_id #{data["account_id"]}, fetch_using #{fetch_using.inspect}"
    fetched_entity = fetch_using.blank? ? nil : entity_type.where(fetch_using[:conditions]).joins(fetch_using[:joins]).select(fetch_using[:select]).where(account_id: data["account_id"]).first
    if fetched_entity.blank?
      fetched_entity = self.create(data, config) unless fetch[:create_if_empty].blank?
      fetched_entity = data[fetch[:use_if_empty]] unless fetch[:use_if_empty].blank?
    end
    fetched_entity = fetched_entity[fetch[:field_type]] if fetch[:data_type] && fetch[:field_type] && fetched_entity
    fetched_entity
  end

  def save(data, config)
    if ((data.is_a?(Helpdesk::Ticket) or data.is_a?(Itil::Problem) or data.is_a?(Itil::Change) or data.is_a?(Itil::Release)) && !data.status.blank?) or ((data.is_a?(Helpdesk::Note) or data.is_a?(Itil::Note)) && (data.notable or !data.notable.blank?))
      config[:integration_user] ? config[:integration_user].make_current : make_system_user_as_current unless data.is_a?(Helpdesk::Note) || data.is_a?(Itil::Note)
      if data.is_a?(Helpdesk::Ticket)
        data.skip_closure_rules = true
        data.save_ticket! 
      elsif data.is_a?(Helpdesk::Note) || data.is_a?(Itil::Note)
        data.user ? data.user.make_current : make_system_user_as_current
        data.is_a?(Helpdesk::Note) ? data.save_note! : data.save!
      elsif data.is_a?(Itil::Problem)
        data.skip_closure_rules = true
        data.save_itil_module!
      else
        data.save!   
      end
    end
  end

  def create(data, config)
    entity_type = config[:entity]
    if config[:create_params]
     replace_liquid_values(config[:create_params], data)
     entity_type.new(config[:create_params]) 
    else
      entity_type.new
    end
  end

  private 
    def make_system_user_as_current
      account = Account.current
      system_user = account.system_user_from_cache
      system_user ? system_user.make_current : User.find_by(email: account.admin_email).make_current
    end
  end
  end
end
