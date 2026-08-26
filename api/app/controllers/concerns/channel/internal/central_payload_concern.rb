# frozen_string_literal: true
module Channel
  module Internal
    module CentralPayloadConcern
      extend ActiveSupport::Concern

      included do
        private

        def scoper
          Account.current.safe_send(Channel::Internal::DevopsChannelConstants::MODULE_MAPPING[@filter_params[:module]])
        end

        def collect_params
          @keys = params[cname]
          @filter_params = params
        end

        def push_data_to_central
          @item.devops_push_to_central(collect_changes) if @item.respond_to?(:devops_push_to_central)
        end

        def collect_changes
          payload = @item.collect_properties_v2.with_indifferent_access
          payload.dig(:central_changes, :model_changes)
                 .merge!({ "#{@filter_params[:applied_action]}": { "#{@filter_params[:applied_entity]}": @filter_params[:data] } })
          payload
        end

        def filter_params_validator
          @params_validator ||= Channel::CentralPayloadFilterValidation.new(@filter_params)
        end

        def validate_filter_params(additional_fields = [])
          @keys.permit(*Channel::Internal::DevopsChannelConstants::CALLBACK_PERMITTED_FIELDS, *additional_fields)
          return render_custom_errors(filter_params_validator, true) unless validate_params
        end

        def validate_params
          filter_params_validator.valid?
        end

        def load_parent_object(items = scoper)
          @item = items.find_by(id: @filter_params[:id])
          log_and_render_404 if @item.blank?
        end

        def push_disassociation_to_central(response_body)
          @filter_params = response_body.select { |key, _value| Channel::Internal::DevopsChannelConstants::CALLBACK_PERMITTED_FIELDS.include?(key) }
          Rails.logger.error "Error occurred while pushing disassociation payload to central #{ErrorHelper.build_error_response(ErrorHelper.format_error(filter_params_validator.errors, { }))}" and return unless validate_params
          push_data_to_central
        end
      end
    end
  end
end
