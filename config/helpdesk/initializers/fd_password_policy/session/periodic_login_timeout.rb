module FDPasswordPolicy
  module Session

    module PeriodicLoginTimeout
      def login_period_stale?
        !stale_record.nil? || (record && record.periodic_logged_out?)
      end
  
      private
      def enforce_periodic_login
        if login_period_stale?
          self.stale_record = record
          self.record = nil
        end
      end
    end
  end
end
