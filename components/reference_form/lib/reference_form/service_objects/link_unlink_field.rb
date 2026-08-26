# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class LinkUnlinkField
      include Export::Util

      attr_reader :workspace, :form, :field, :all_forms, :form_ids

      def initialize(attributes)
        @workspace = Account.current.workspaces_from_cache_by_display_ids[attributes[:workspace_id].to_i]
        @form = @workspace.send(workspace_form_association)
        @field = @form.find_field_by(:id, attributes[:field_id])
        @all_forms = attributes[:all_forms]
        @form_ids = attributes[:form_ids]
      end

      def link
        link_field
      end

      def unlink
        unlink_field
      end

      private

      # Override in module service.
      def workspace_form_association
      end

      def link_field
        success_items, failure_items = [], []
        fetch_items.find_in_batches do |item_batch|
          item_batch.each do |item|
            linked_field = item.create_field(link_field_hash)
            if linked_field.errors.any?
              failure_items << failure_link_hash(item, linked_field)
            else
              item.push_custom_field_central_changes([linked_field.id], :created)
              item.populate_configuration
              success_items << item.id
            end
          end
        end
        if success_items.any?
          SidekiqWorker.enqueue(DerivedFieldSyncWorker, {
            reference_field_id: field.id,
            reference_form_id: form.service_form_id,
            workspace_id: workspace.display_id,
            derived_form_ids: success_items
          })
        end
        send_link_unlink_status_email(success_items, failure_items, :link)
      end

      def unlink_field
        success_items, failure_items = [], []
        fetch_items.find_in_batches do |item_batch|
          item_batch.each do |item|
            derived_field = item.active_fields.detect { |d_field| d_field.derived && (d_field.reference['field_id'] == @field.id) && (d_field.reference['form_id'] == @form.service_form_id)  }
            next if derived_field.nil?
            unlinked_field = item.update_field(derived_field.id, { deleted: true })
            if unlinked_field.errors.any?
              failure_items << item.id
            else
              item.push_custom_field_central_changes([unlinked_field.id], :deleted)
              success_items << item.id
              NullifyCustomFields::CatalogFormservDelete.new.perform({ item_id: item.id, field_id: derived_field.id })
            end
          end
        end
        send_link_unlink_status_email(success_items, failure_items, :unlink)
      end

      def fetch_items
        all_forms ? form.derivable_forms : form.derivable_forms.where(id: form_ids)
      end

      def link_field_hash
        ReferenceForm::FieldBlueprint.render_as_hash(@field, view: :link_hash, form: @form)
      end

      # Override in module service if required.
      def failure_link_hash(item, linked_field)
        { item_name: item.name, failure_reason: generate_failure_reason(linked_field) }
      end

      # Override in module service.
      def generate_failure_reason(linked_field)
      end

      def send_link_unlink_status_email(success_items, failure_items, action)
        email_args = {
          user: User.current,
          type: failure_items.blank? ? :success : :failure,
          success_count: success_items.size,
          field_name: field.label_value
        }
        total_count = fetch_items.size
        email_args.merge!({ failed_count: failure_items.size, total_count: total_count, file_path: build_error_file(failure_items, action) }) if failure_items.present?
        email_args[:subject] = get_email_subject(failure_items.blank?, action, total_count)
        send("#{action}_mailer_class").send_email(email_args).deliver_custom
      end

      def build_error_file(failure_items, action)
        return if action == :unlink
        csv_string = CSVBridge.generate do |csv|
          failure_items.each do |failure_link|
            csv << get_csv_entry(failure_link)
          end
        end
        csv_header = get_csv_header
        csv_string = csv_header + csv_string
        write_to_error_file(csv_string)
      end

      # Override in module service.
      def get_csv_entry(failure_link)
      end

      # Override in module service.
      def get_csv_header
      end

      # Override in module service.
      def write_to_error_file(string)
      end

      # Override in module service.
      def get_email_subject(success, action, total_count)
      end

      # Override in module service. Mail templates should reside in module component views, hence mailer class should also be module specific.
      def link_mailer_class
      end

      # Override in module service. Mail templates should reside in module component views, hence mailer class should also be module specific.
      def unlink_mailer_class
      end
    end
  end
end
