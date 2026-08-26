# frozen_string_literal: true
module FormService
  module FormAccess
    class BaseFormContext
      def form_name
        self.class::FORM_NAME
      end

      def module_id
        self.class::MODULE_ID
      end

      def override_create_global?
        false
      end
    end
  end
end
