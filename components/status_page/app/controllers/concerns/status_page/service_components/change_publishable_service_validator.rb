# frozen_string_literal: true

module StatusPage
  module ServiceComponents
    module ChangePublishableServiceValidator
      extend ::ActiveSupport::Concern

      private

      def validate_change
        validate_change_visibility
      end

      def validate_change_visibility
        return false unless @change.deleted?

        render_data(
          { code: ::I18n.t('application_errors.bad_request'), message: ::I18n.t('itil.status_page.publishable_services_deleted_change') },
          status: 400
        )
        true
      end
    end
  end
end
