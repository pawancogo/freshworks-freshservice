# frozen_string_literal: true
module Users
  module CloudSync
    class Validation
      # Common payload validations
      class BasePayload < ApiValidation
        MANDATORY_FIELD_ARRAY = [:email, :external_id, :first_name].freeze

        def initialize(params, user)
          @params = params
          @user = user
          super(params, nil, true)
        end

        attr_accessor :first_name, :last_name, :email, :phone, :mobile, :description, :external_id, :secondary_emails
        attr_accessor :job_title, :user_emails_attributes, :address, :background_information

        validates :first_name, :last_name, data_type: { rules: String}, custom_length: { maximum: User::FRESHID_V2_FIELD_MAX_LENGTH }, if: -> { Account.current.freshid_org_v2_enabled? }
        validates :first_name, :last_name, data_type: { rules: String}, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }, unless: -> { Account.current.freshid_org_v2_enabled? }
        validates :description, :background_information, :address, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }
        validates :phone, :mobile, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: 20, minimum: 7, message: :too_long_too_short }
        validates :email, custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address', allow_nil: true }
        validates :secondary_emails, data_type: { rules: Array }, array: { custom_format: { with: ApiConstants::EMAIL_VALIDATOR, accepted: :'valid email address' }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
        validates :secondary_emails, custom_length: { maximum: ContactConstants::MAX_OTHER_EMAILS_COUNT, message_options: { element_type: :values } }
        validates :external_id, {data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING } }
        validate :mandatory_fields

        protected

        def mandatory_fields
          MANDATORY_FIELD_ARRAY.each do |field|
            value = @params[field]
            errors.add(field, :mandatory_field_error, child: field.to_s) if value.blank?
          end
        end

        def build_all_emails
          [email, *(secondary_emails || [])].compact.uniq
        end
      end

      # Update payload validations
      class UpdatePayload < BasePayload
        validate :check_secondary_emails_for_primary_email, if: -> { secondary_emails }
        validate :validate_all_emails

        private

        def check_secondary_emails_for_primary_email
          return unless email && secondary_emails.include?(email)

          errors.add(:secondary_emails, :cant_add_primary_resource_to_others, resource: email, attribute: 'secondary_emails', status: 'primary email')
        end

        def validate_all_emails
          build_all_emails.each do |email_address|
            next if email_belongs_to_current_user?(email_address)

            if email_taken?(email_address)
              field = (email_address == email) ? :primary_email : :secondary_emails
              errors.add(field, :email_already_taken, invalid_emails: email_address)
            end
          end
        end

        # rubocop:disable Rails/DynamicFindBy, Cop/CopDisableFinder
        def email_belongs_to_current_user?(email_address)
          response = Account.current.login_with_alias? ? Freshid::V2::Models::User.find_by_alias(email_address) : nil
          user_email = Account.current.user_emails.find_by(email: email_address)
          user_by_email = Account.current.users.find_by(email: email_address)

          (response && @user.freshid_user_id == response.id) ||
            (user_email && user_email.user_id == @user.id) ||
            (user_by_email && @user.id == user_by_email.id)
        end

        def email_taken?(email_address)
          Account.current.user_emails.exists?(email: email_address) ||
            (Account.current.login_with_alias? && Freshid::V2::Models::User.find_by_alias(email_address))
        end
      end

      # Create payload validations
      class CreatePayload < BasePayload
        validate :check_contact_for_email_before_adding_secondary_emails, if: -> { secondary_emails.present? }
        validate :check_if_email_is_present?
        validate :validate_all_emails

        private

        def check_if_email_is_present?
          errors.add(:email, :conditional_not_blank, child: 'email') if email.blank?
        end

        def check_contact_for_email_before_adding_secondary_emails
          errors.add(:email, :conditional_not_blank, child: 'secondary_emails') if email.blank?
        end

        def validate_all_emails
          duplicate_found = false

          build_all_emails.each do |email_address|
            user_email = Account.current.user_emails.find_by(email: email_address)
            response = Account.current.login_with_alias? ? Freshid::V2::Models::User.find_by_alias(email_address) : nil

            next if user_email.nil? && response.nil?

            field = (email_address == email) ? :primary_email : :secondary_emails
            errors.add(field, :email_already_taken, invalid_emails: email_address)
            duplicate_found = true
          end

          duplicate_found
        end
        # rubocop:enable Rails/DynamicFindBy, Cop/CopDisableFinder
      end
    end
  end
end
