# frozen_string_literal: true

# Note: This file will be moved to a separate gem
#
# This will support dynamic scopes based on the account mode
#
# Example:
# class Catalog::Item < ApplicationRecord
#   strategic_scope :active
#
#   scope :active_msp, -> { where(deleted: false) }
#   scope :active_itsm, -> { where(deleted: true) }

#   strategic_scope :another_scope
#   scope :another_scope_msp, -> { where(deleted: false) }
# end
#
# This will call a scope :active_msp and :active_itsm based on the account mode
# If the account is in msp mode, the scope :active_msp will be used
# If the account is in itsm mode, the scope :active_itsm will be used
#
# If the scope for the account mode is not defined, it will call self, which will return the previous scope in the chain / the class scope
#
# In the caller function, we have to use the scope without account mode
module Msp
  module Model
    module StrategicScope
      extend ActiveSupport::Concern

      module ClassMethods
        def strategic_scope(scope_name, *args)
          scope scope_name, ->(*args) {
            if respond_to?("#{scope_name.to_s}_#{Account.current.mode}")
              send("#{scope_name.to_s}_#{Account.current.mode}", *args)
            else
              self
            end
          }
        end
      end
    end
  end
end
