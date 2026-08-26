# frozen_string_literal: true
module Users
  module CloudSync
    class TransformPayload
      attr_reader :account, :payload, :user

      def initialize(args, user = nil)
        @payload = args
        @user = user
      end

      def perform
        @payload = permit_freshservice_fields(@payload)
        sanitize_params
        delete_group_id_for_update
        map_names_to_ids
        @payload
      end

      def transform_user_emails_attributes
        construct_email_objects
        update_or_create = @user ? :update : :create
        attrs = build_user_emails_attributes(update_or_create: update_or_create)
        @payload.delete(:secondary_emails)
        @payload[:user_emails_attributes] = attrs
        @payload
      end

      private

      def permit_freshservice_fields(payload)
        allowed_fields = CloudSync::Constants::VALID_FRESHSERVICE_FIELDS
        payload.slice(*allowed_fields)
      end

      def build_user_emails_attributes(update_or_create:)
        email_attributes = []
        primary_email = @email_objects[:primary_email]
        primary_email_changed = @user&.email != primary_email

        is_fid_v2 = update_or_create == :update && Account.current.freshid_org_v2_enabled?
        existing_primary_id = is_fid_v2 ? @user&.primary_email&.id : nil

        email_attributes += attributes_for_old_emails(primary_email, primary_email_changed, existing_primary_id, is_fid_v2)
        email_attributes += attributes_for_new_emails(primary_email, existing_primary_id, is_fid_v2, update_or_create)

        email_attributes += attributes_for_destroyed_emails(primary_email_changed) if update_or_create == :update

        Hash[(0...email_attributes.size).zip email_attributes]
      end

      def attributes_for_old_emails(primary_email, primary_email_changed, existing_primary_id, is_fid_v2)
        @email_objects[:old_email_objects].each_with_object([]) do |user_email, attrs|
          if primary_email_changed && user_email.email == primary_email
            attrs << {
              'email' => user_email.email,
              'id' => existing_primary_id,
              'primary_role' => true
            } if is_fid_v2
          elsif primary_email_changed && user_email.email == @user.email
            @email_objects[:new_emails] << user_email.email
          else
            attrs << {
              'email' => user_email.email,
              'id' => user_email.id,
              'primary_role' => user_email.email == primary_email
            }
          end
        end
      end

      def attributes_for_new_emails(primary_email, existing_primary_id, is_fid_v2, update_or_create)
        @email_objects[:new_emails].each_with_object([]) do |email, attrs|
          if update_or_create == :create || (update_or_create == :update && email != primary_email)
            attrs << {
              'email' => email,
              'primary_role' => email == primary_email
            }
          end

          if is_fid_v2 && email == primary_email
            attrs << {
              'email' => email,
              'id' => existing_primary_id,
              'primary_role' => true
            }
          end
        end
      end

      def attributes_for_destroyed_emails(primary_email_changed)
        destroyed = @user.user_emails - @email_objects[:old_email_objects]
        destroyed.each_with_object([]) do |user_email, attrs|
          next if primary_email_changed && user_email.email == @user.email
          attrs << {
            'email' => user_email.email,
            'id' => user_email.id,
            '_destroy' => true
          }
        end
      end

      def construct_email_objects
        @email_objects = {}

        secondary_emails = @payload[:secondary_emails]&.map(&:downcase)&.uniq || []
        primary_email = @payload[:email]&.downcase
        all_emails = secondary_emails + [primary_email]

        @email_objects[:primary_email] = primary_email
        @email_objects[:secondary_emails] = Account.current.user_emails.where(email: secondary_emails)
        @email_objects[:old_email_objects] = Account.current.user_emails.where(email: all_emails)
        @email_objects[:new_emails] = all_emails - @email_objects[:old_email_objects].pluck(:email)
      end

      def sanitize_params
        CloudSync::Constants::VALID_FRESHSERVICE_FIELDS.each do |field|
          sanitize_field!(field) if @payload[field].present?
        end
      end

      def sanitize_field!(field)
        value = @payload[field]
        sanitized = sanitize_value(value)
        sanitized.blank? ? @payload.delete(field) : @payload[field] = sanitized
      end

      def sanitize_value(value)
        if value.is_a?(String)
          Rails::Html::FullSanitizer.new.sanitize(value.strip)
        elsif value.is_a?(Array)
          value.map { |v| sanitize_value(v) }
        else
          value
        end
      end

      def delete_group_id_for_update
        @payload.delete(:group_id) if @user
      end

      def map_names_to_ids
        CloudSync::Constants::TRANSFORMABLE_NAME_FIELDS.each do |key, scope_lambda|
          name = @payload.delete(key)&.strip
          next if name.blank?

          record = scope_lambda.call.find_by(name: name)
          @payload[key] = record.id if record.present?
        end
      end
    end
  end
end
