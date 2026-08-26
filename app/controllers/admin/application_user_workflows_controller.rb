# frozen_string_literal: true
module Admin
  class ApplicationUserWorkflowsController < WorkflowsController
    before_action { |c| c.requires_feature :cmdb }

    layout false

    def fetch_mod_custom_fields
      return create_error('Invalid Module Type') unless params[:mod].eql?('application'.freeze)

      data = application_user_custom_fields(params[:mod_id])
      res = ActiveSupport::JSON.encode(data)
      render json: res
    end

    private

    def reorder_scoper
      scoper
    end

    def module_type
      :application_user
    end

    def module_scope_name
      'applicationuser_workflows'
    end

    def scheduled_wf_human_name
      I18n.t('admin.workflow.scheduled_application_user_workflow')
    end

    def set_workflow_type
      @workflow_type = Workflow::Constants::SCHEDULED_WF_TYPE if action_name == 'destroy'
      super
    end

    def edit_subconditions_data(filter_data)
      return if filter_data.blank?

      filter_data.first[1].select { |f| f[:subconditions].present? }.each do |filter|
        # filter['subconditions'].keys might have deleted item ids
        keys = current_account.cmdb_applications.where('id IN (?)', filter[:subconditions].keys).select(:id).map { |i| "#{i.id}" }
        subconditions = {}
        keys.each do |key|
          subconditions[key] = {
            'edit_data' => filter[:subconditions][key],
            'choices' => application_user_custom_fields(key)
          }
        end
        filter.merge!({ 'subconditions' => subconditions })
      end
    end

    def wf_placeholders
      options = { application_user: application_user_placeholders }
      super(options)
    end

    def add_custom_events(events)
      events # this is inherited as it is since, events is not implemented yet.
    end

    def add_custom_filters(filters) end

    def add_custom_actions (actions) end

    def wf_params_hash # used in workflow store
      params_hsh = {
        events: events_list,
        actions: actions_list,
        conditions: filter_list,
        associated_dropdown: target_actions,
        placeholders: wf_placeholders
        # placeholder_dropdown: associate_placeholders
      }
      super(params_hsh)
    end
  end
end
