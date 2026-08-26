module Helpdesk
  module Services
    module ProcessSave

      def process_save
        #Handles module creation failure due to duplicate display id.
        tries = 1
        begin
          yield
        rescue ActiveRecord::RecordNotUnique => e
          object_name = self.class.name.demodulize.downcase
          if e.message =~ /on_account_id_and_display_id/
            if (tries -= 1) >= 0
              reset_display_id(object_name)
              retry
            end
          else
            Rails.logger.error e.backtrace
            NewRelic::Agent.notice_error(e, {:description => "Error occured when saving #{object_name}"})
          end
        end
      end

      def reset_display_id(object_name)
        self.display_id = nil
        display_id_key = Redis::RedisKeys.key("#{object_name}_display_id".to_sym, self.account_id)
        newrelic_begin_rescue { RedisDisplayId.reset(display_id_key) }
      end

    end
  end
end
