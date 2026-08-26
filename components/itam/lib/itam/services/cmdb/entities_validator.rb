# frozen_string_literal: true

module Itam
  module Services
    module Cmdb
      class EntitiesValidator < ApplicationService
        Result = Struct.new(:valid, :normalized_ids, :errors, :delegator, keyword_init: true)

        def validate(params, validation_action)
          return Result.new(valid: false, errors: { base: ['Unsupported action'] }) unless validation_action == :create
          validation = ::Itil::CiAssociationsValidation.create(params)
          return Result.new(valid: false, errors: validation.errors.to_hash) unless validation.valid?(validation_action)
          delegator = ::Itil::CiAssociationsDelegator.new(params)
          return Result.new(valid: false, errors: delegator.errors, delegator: delegator) unless delegator.valid?(validation_action)
          normalized_ids = normalized_ids_from(delegator)
          error_response = error_response_from(delegator)
          return Result.new(valid: false, errors: error_response.to_s, delegator: delegator) if all_empty?(delegator)
          Result.new(valid: true, normalized_ids: normalized_ids, errors: error_response.to_s, delegator: delegator)
        end

        def normalized_ids_from(delegator)
          {
            asset_ids:       delegator.asset_ids,
            device_ids:      delegator.device_ids,
            resource_ids:    delegator.resource_ids,
            businessapp_ids: delegator.businessapp_ids
          }
        end

        def error_response_from(delegator)
          return [] if delegator.invalid_ids.blank?

          delegator.invalid_ids.flat_map do |category, errors_array|
            errors_array.map do |err|
              {
                category: category,
                id:       err['id'],
                code:     err['code'],
                msg:      err['msg']
              }
            end
          end
        end

        def all_empty?(delegator)
          delegator.all_empty
        end
      end
    end
  end
end
