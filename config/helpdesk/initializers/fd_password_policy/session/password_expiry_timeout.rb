# frozen_string_literal: true

module FDPasswordPolicy
  module Session

    module PasswordExpiryTimeout

      def self.included(klass)
        klass.class_eval do
          after_persisting :enforce_password_expiry
        end
      end

      def password_stale?
        !stale_record.nil? || (controller.cookies['_itildesk_session'] && record && record.password_expired?)
      end
  
      private
      def enforce_password_expiry
        if password_stale? && record
          record.password_expired = true
          self.stale_record = record
          self.record = nil
        end
      end
    end
  end
end
