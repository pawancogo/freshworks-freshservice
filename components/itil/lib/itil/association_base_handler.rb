# frozen_string_literal: true
module Itil
  class AssociationBaseHandler
    attr_accessor :base_item, :associated_item_type, :associated_items
    def initialize(base_item:, associated_items:, associated_item_type:)
      @base_item = base_item
      @associated_items = associated_items
      @associated_item_type = associated_item_type
    end

    def link_association
      ActiveRecord::Base.transaction do
        begin
          safe_send("link_#{associated_item_type.to_s.pluralize}", base_item, Array(associated_items))
        rescue => err
          Rails.logger.error("Error while linking association - #{base_item.inspect}, associated_items - #{associated_items} - error - #{err.inspect}")
          NewRelic::Agent.notice_error(err, {description: 'Error while linking the itil associations'})
          raise ActiveRecord::Rollback
        end
      end
    end

    def unlink_association
      ActiveRecord::Base.transaction do
        begin
          safe_send("unlink_#{associated_item_type.to_s.pluralize}", base_item, Array(associated_items))
        rescue => err
          Rails.logger.error("Error while linking association - #{base_item.inspect}, associated_items - #{associated_items} - error - #{err.inspect}")
          NewRelic::Agent.notice_error(err, {description: 'Error while linking the itil associations'})
          raise ActiveRecord::Rollback
        end
      end
    end
  end
end
