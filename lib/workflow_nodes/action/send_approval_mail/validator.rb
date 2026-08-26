# frozen_string_literal: true
module WorkflowNodes
  module Action
    module SendApprovalMail
      class Validator < WorkflowNodes::Action::BaseValidator
        include WorkflowNodes::Action::SendApprovalMail::Constants

        attr_reader :approval_type, :group_name, :meta

        validate :validate_value_array
        validate :validate_approval_type
        validates :group_name, presence: true, data_type: { rules: String }, if: -> { Account.current.parallel_approvals? }
        validate :validate_meta_structure

        def initialize(params)
          super(params)
          @meta = params[:meta]
          @group_name = params[:group_name]
          @approval_type = params[:approval_type]
        end

        private

        def validate_value_array
          return if @from_sandbox && value.empty?

          errors.add(:value, 'value must be an Array with values') and return unless value.is_a?(Array) && value.any?

          index = 0
          while index < value.size
            entry = value[index]
            unless entry.is_a?(Hash)
              errors.add(:value, "Entry at index #{index} must be a Hash")
              index += 1
              next
            end

            errors.add(:value, "Invalid type '#{entry[:type]}' at index #{index}") unless PERMITTED_VALUE_KEYS.include?(entry[:type])
            errors.add(:value, "Value can't be nil, '#{entry[:type]}' at index #{index}") if entry[:value].nil?
            validate_constants(entry, index)
            index += 1
          end
        end

        def validate_constants(entry, index)
          case entry[:type]
          when 'const_users'
            errors.add(:value, "Invalid const_users value at index #{index}. Must be <= 0") unless entry[:value].to_i <= 0
          when 'cab_agents', 'user_data'
            errors.add(:value, "Invalid #{entry[:type].to_s} value at index #{index}. Must be a numeric and a positive integer") unless entry[:value].to_i > 0 && entry[:value].to_s.match?(/^\d+$/)
          else
            false
          end
        end

        def validate_approval_type
          return unless value.size > 1

          valid_approval_types = Itil::Approval::APPROVAL_TYPES_BY_KEY.include?(approval_type.to_i)
          errors.add(:approval_type, 'must be one of [1, 2, 3, 4, 5]') if approval_type.nil? || !valid_approval_types
        end

        def validate_meta_structure
          errors.add(:meta, 'meta must be a Hash') and return unless meta.is_a?(Hash)

          invalid_keys = meta.keys.map(&:to_s) - PERMITTED_META_KEYS
          errors.add(:meta, "Invalid meta keys: #{invalid_keys.join(', ')}") if invalid_keys.any?
        end

        def skip_validation?
          meta.nil? # skipping for older formats
        end
      end
    end
  end
end
