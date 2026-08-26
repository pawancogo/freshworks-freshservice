# frozen_string_literal: true
module ApiIntegrations
  class ApplicationWidgetDelegator < BaseDelegator
    include ApiIntegrations::WidgetConstants
    include ArchivalConcern
    attr_accessor :item

    validate :validate_parent_id, if: -> { self[:module_id] && self[:item_id] }

    def validate_parent_id
      model_name = MODEL_NAME_BY_ID[self[:module_id]]
      item = Account.current.public_send(model_name).find_by(display_id: self[:item_id])
      item = fetch_archived_entity(self[:item_id], true) if item.nil? && model_name.eql?('tickets')
      errors.add(:no_item, :item_not_found) and return unless item
      self.item = item
    end
  end
end
