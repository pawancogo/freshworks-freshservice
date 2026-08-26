# frozen_string_literal: true
module Seeds
  module Workspace
    module Itsm
      class ProblemForm < Seeds::BaseFixture
        attr_reader :workspace_id

        def initialize(workspace_id: current_workspace.display_id)
          @workspace_id = workspace_id
        end

        def seed
          enqueue_seed_worker
        end

        def seed_workspace_problem_form
          seed_problem_form
        end

        def workspace
          current_workspace
        end

        def account
          current_account
        end

        private

        def enqueue_seed_worker
          Rails.logger.info("workspace_id: in problemForm workspace enqueue seed worker #{workspace_id}")
          GlobalSidekiqWorker.enqueue(
            Problem::FormSeedWorker,
            {
              current_account_id: current_account.id,
              workspace_id: workspace_id
             }
          )
        end

        def seed_problem_form
          return if workspace_id == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID

          seed_local_workspace_form if account.itsm_problem_formserv_migration? && write_to_formserv?
        end

        def enqueue_reconciliation(form)
          GlobalSidekiqWorker.enqueue(
            Problem::FormservWriteReconciliationWorker,
            {
              current_account_id: account.id,
              use_case: "seed",
              form_scope: "workspace",
              service_form_id: form.service_form_id,
              workspace_id: workspace_id
            }
          )
        rescue StandardError => e
          Rails.logger.error("[Formserv WriteReconciliation] Failed to enqueue workspace seed reconciliation " \
                             "for account: #{account.id}, workspace: #{workspace_id} - #{e.message}")
        end

        def write_to_formserv?
          config = account.formserv_module_configuration_from_cache('Itil::ProblemField')
          config&.write_mode_formserv? || false
        end

        def seed_local_workspace_form
          Rails.logger.info("seed local workspace form: for workspace in seed_local_workspace_form: #{workspace_id}")
          form_context = Itil::WorkspaceProblemFormContext.new
          form_access_service = FormService::FormAccess::FormAccessService.new(form_context)
          visible_global_fields = account.global_problem_form.fields.select { |field| !field.deleted }
          fields_hash = visible_global_fields.map do |global_field|
            build_field_hash(global_field, account.global_problem_form)
          end

          Rails.logger.info("seed local workspace form: for workspace in seed_local_workspace_form before account.workspace call : #{workspace_id}")
          workspace = account.workspaces_from_cache_by_display_ids[workspace_id.to_i]
          Rails.logger.info("seed local workspace form: for workspace in seed_local_workspace_form after account.workspace call : #{workspace_id}")
          form = form_access_service.create_form(workspace, fields_hash)

          Rails.logger.info("Seeded local workspace problem form for workspace: #{workspace_id} with form ID: #{form.id}")
          enqueue_reconciliation(form)
        end

        def build_choices_array(global_field)
          global_field.choices.map do |choice|
            {
             id: choice.safe_send('id'),
             type: choice.safe_send('type'),
             internal_name: choice.safe_send('internal_name'),
             value: choice.safe_send('value'),
             position: choice.safe_send('position'),
             editable: choice.safe_send('editable'),
             custom: choice.safe_send('custom'),
             dependent_ids: choice.safe_send('dependent_ids') || {},
             choice_options: choice.safe_send('choice_options') || {},
             field_id: choice.safe_send('field_id')
            }.compact
          end
        end

        def build_field_hash(global_field, global_form)
          choices = build_choices_array(global_field) if global_field.choices.present?

          global_field_options = global_field.field_options || {}

          if global_field_options.is_a?(String)
            begin
              global_field_options = JSON.parse(global_field_options)
            rescue JSON::ParserError
              global_field_options = {}
            end
          end

          global_field_options = global_field_options.to_h if global_field_options.respond_to?(:to_h)
          global_field_options = {} unless global_field_options.is_a?(Hash)

          merged_field_options = global_field_options.deep_dup
          merged_field_options['reference'] = {
           'form_id' => global_form.service_form_id,
           'field_id' => global_field.id
          }.to_json

          field_hash = {
           id: global_field.id,
           label: global_field.label,
           name: global_field.name,
           placeholder: global_field.placeholder,
           type: global_field.type,
           position: global_field.position,
           required: global_field.required,
           deleted: false,
           default: global_field.default,
           derived: true,
           reference: {
            form_id: global_form.service_form_id,
            field_id: global_field.id
           },
           custom: global_field.custom,
           field_options: merged_field_options,
          }

          field_hash[:column_name] = global_field.column_name if global_field.column_name.present?
          field_hash[:choices] = choices if choices.present?

          field_hash
        end
      end
    end
  end
end
