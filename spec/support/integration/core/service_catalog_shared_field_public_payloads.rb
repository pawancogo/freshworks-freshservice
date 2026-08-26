# frozen_string_literal: true

module Integration
  module Core
    # Payload builder mirroring freshservice_automation Api::V2::SharedFields#generate_common_payload
    # for public v2 shared-field create request specs.
    module ServiceCatalogSharedFieldPublicPayloads
      # Included (not extended) into request specs so payload helpers are available in examples.

      # @param label [String]
      # @param field_type [String]
      # @param placeholder [String, nil]
      # @param choices [Array, nil]
      # @param additional_options [Hash]
      # @param prefill_value [Object, nil]
      # @return [Hash] String-keyed payload for +shared_field+ JSON
      def generate_common_payload(label, field_type, placeholder = nil, choices = nil, additional_options = {}, prefill_value = nil)
        payload = {
          'field_type' => field_type,
          'label' => label,
          'field_options' => {
            'visible_in_portal' => true,
            'visible_in_agent_portal' => true,
            'displayed_to_requester' => true,
            'requester_can_edit' => true,
            'visible_in_public' => false,
            'required_for_create' => false,
            'required_for_closure' => false
          },
          'required' => false
        }

        placeholder_supported_types = %w[custom_text custom_paragraph custom_big_number custom_decimal custom_url]
        payload['placeholder'] = placeholder if placeholder && placeholder_supported_types.include?(field_type)

        payload['choices'] = choices if choices

        if additional_options.present?
          if additional_options['field_options']
            payload['field_options'].merge!(additional_options['field_options'])
            remaining_options = additional_options.dup
            remaining_options.delete('field_options')
            payload.merge!(remaining_options) if remaining_options.present?
          else
            payload.merge!(additional_options)
          end
        end

        payload['field_options']['prepopulation_value'] = prefill_value if prefill_value

        payload
      end
    end
  end
end
