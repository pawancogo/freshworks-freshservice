# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class BackgroundUpdateField
      include Export::Util

      attr_reader :workspace, :form, :field, :current_field_label, :attributes, :new_field_label, :conflict_forms

      def initialize(attributes)
        @workspace = Account.current.workspaces_from_cache_by_display_ids[attributes.delete(:workspace_id).to_i]
        @form = @workspace.send(workspace_form_association)
        @field = @form.find_field_by(:id, attributes.delete(:field_id))
        @current_field_label = @field.label_value
        @attributes = attributes
        @new_field_label = @field.content_field? ? @attributes.dig(:field_options, :content_name) : @attributes[:label]
      end

      def call
        if validate_update
          perform_update
        else
          send_update_status_email(:failure_linked_form)
        end
      ensure
        form.update_field(field.id, field_options: post_update_field_options)
      end

      private

      def validate_update
        @conflict_forms = []
        linked_form_ids = ServiceCatalog::ServiceObjects::SharedFieldAssociationsService.new(form_id: form.service_form_id, field_id: field.id).modify_field_associations
        form.derivable_forms.where(service_form_id: linked_form_ids).find_in_batches(batch_size: 500) do |linked_forms|
          linked_forms.each do |linked_form|
            linked_form.flat_fields.each do |linked_form_field|
              if linked_form_field.label_value == new_field_label
                @conflict_forms << conflict_hash(linked_form)
                break
              end
            end
          end
        end
        @conflict_forms.empty?
      end

      def perform_update
        send_update_status_email(:failure_field) and return unless ReferenceForm::ServiceObjects::ValidateField.label_uniqueness?(form, new_field_label)
        @field = form.update_field(field.id, attributes)
        if @field.errors.any?
          Rails.logger.error "Error for update field #{Account.current.id}, #{form.service_form_id}, #{@field.id}: "
        else
          send_update_status_email(:success)
        end
      end

      def send_update_status_email(type)
        email_args = {
          user: User.current,
          type: type,
          old_field_label: current_field_label,
          new_field_label: new_field_label
        }
        email_args.merge!({ conflict_count: conflict_forms.size, file_path: build_error_file(conflict_forms) }) if conflict_forms.present?
        email_args[:subject] = get_email_subject(type)
        field_update_mailer_class.send_email(email_args).deliver_custom
      end

      def build_error_file(conflict_forms)
        csv_string = CSVBridge.generate do |csv|
          conflict_forms.each do |conflict_form|
            csv << get_csv_entry(conflict_form)
          end
        end
        csv_header = get_csv_header
        csv_string = csv_header + csv_string
        write_to_error_file(csv_string)
      end

      def post_update_field_options
        post_update_field_options = field.field_options
        post_update_field_options.delete(:update_in_progress)
        post_update_field_options
      end

      # Override in module service if required.
      def conflict_hash(form)
        { form_name: form.name }
      end

      # Override in module service.
      def get_csv_entry(conflict_form)
      end

      # Override in module service.
      def get_csv_header
      end

      # Override in module service.
      def write_to_error_file(string)
      end

      # Override in module service.
      def get_email_subject(type)
      end

      # Override in module service.
      def field_update_mailer_class
      end
    end
  end
end
