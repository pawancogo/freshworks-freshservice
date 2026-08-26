# frozen_string_literal: true
module Itil
  module SaveModelChanges

  def self.included(base)
    base.before_save :store_dirty_changes
  end

  def model_changes
    @model_changes || {}
  end

  def activity_data_hash
    @data_hash ||= generate_activity_hash
  end

  #Adding this method to initial @modal_changes for sandbox account data synced to production
  def get_model_changes
    store_dirty_changes
  end
  
  private

    def store_dirty_changes
      @model_changes = self.changes.symbolize_keys
      # check if this is needed
      self.changes.keys.each do |k|
        if has_attribute?(k) && self.column_for_attribute(k).type == :datetime
          if @model_changes[k.to_sym][0] == @model_changes[k.to_sym][1]
            @model_changes.delete(k.to_sym)
          end
        end
      end
    end
  end
end