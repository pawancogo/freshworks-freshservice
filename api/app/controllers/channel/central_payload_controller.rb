# frozen_string_literal: true
module Channel
  class CentralPayloadController < ApiApplicationController
    include ::Channel::Internal::InternalServicesConcern
    include ::Channel::Internal::CentralPayloadConcern

    skip_before_action :load_object
    before_action :collect_params, :validate_filter_params, :load_parent_object
    assume_identity_before_action(only: :callback, if: -> { request.headers[Channel::Internal::DevopsChannelConstants::ORIGINAL_USER_HEADER].present? })

    def callback
      push_data_to_central
      render_data({ message: 'Accepted' }, status: :accepted)
    end
  end
end
