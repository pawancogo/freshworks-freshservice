# frozen_string_literal: true
module FeatureConcerns
  module TicketSources
  extend ActiveSupport::Concern

  SANDBOX_IGNORE_TOKENS = [:onboarding, :offboarding]
  
  included do
    after_create :enable_source
    after_destroy :disable_source
  end
  
  private
  
  def source_id
    TicketConstants::SOURCE_KEYS_BY_TOKEN[source_token]
  end
  
  def enable_source
    update_visbility(true)    
  end
  
  def disable_source
    update_visbility(false)
  end
  
  def update_visbility(src_visbility)
    return if account.is_sandbox? && SANDBOX_IGNORE_TOKENS.include?(source_token)
    tkt_source = account.ticket_sources.find_by(choice_id: source_id)
    tkt_source ? tkt_source.update_attribute(:visible,src_visbility) : account.clear_ticket_sources_from_cache
  end
  
  def source_token #overriden in the corresponding feature
     Rails.logger.warn "NotImplementedError, #{self.class} has not overriden source_token method. Ticket source visibility is not changed"
  end
  end
end
