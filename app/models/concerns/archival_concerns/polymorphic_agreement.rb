# frozen_string_literal: true
module ArchivalConcerns
  module PolymorphicAgreement
  extend ActiveSupport::Concern

  POLYMORPHIC_ASSOC = {
    'Helpdesk::TagUse' => :taggable_type,
    'Itil::ItTask' => :taskable_type,
    'Itil::Approval' => :approvable_type
  }

  included do
    def update_central_properties_polymorphic_key(params)
      associable_key = POLYMORPHIC_ASSOC[self.class.name]
      params[:central_properties][associable_key] = 'Helpdesk::Ticket' if associable_key
    end
  end
  end
end
