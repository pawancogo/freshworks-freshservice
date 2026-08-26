class TicketFieldsController < CustomFieldsController

  include Ticket::TicketFieldsHelper
  include ::Ticket::TicketField::Memcache
  include GettingStarted::AccountOnboardingConcern

  skip_before_action :check_ticket_field_count
  before_action :custom_field_data, :process_attach_ci_option, :process_public_attachment_option, only: :update
  after_action :save_onboarding_progress, only: [:update], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

  def index
    @ticket_fields = current_portal.optimised_ticket_fields_scoper(workspace: Workspace.current).all_state_ticket_fields.to_a
    @section_data = current_account.ticket_sections.includes(:section_fields, :section_picklist_mappings)
    @section_limit = Helpdesk::TicketField.section_limit
    static_field = Account.current.ticket_fields.static_fields_by_strategy
    @ws_field_json = ticket_field_hash(static_field, current_account)
    respond_to do |format|
      format.html {
        @type_visible = type_visible_in_form_fields?
        if @type_visible
          type_field = @ticket_fields.detect { |i| i[:name].eql?('ticket_type') }
          type_field.dom_type = 'dropdown' if type_field.dom_type.eql?('hidden')
        end
        @attach_ci_visible = Helpdesk::TicketField.is_attach_ci_visible?(current_account)
        @ticket_field_json = ticket_field_hash(@ticket_fields, current_account)
        @section_data_json = section_data_hash(@section_data, current_account)
        @ci_fields_json = Cmdb::AssetAssociationConfigFields.get_headers_for(:ticket) if Account.current.features_included?(FeatureConstants::CMDB)
        if msp_enabled?
          dept_field = @ticket_field_json.detect {|tf| tf[:field_type].eql?("default_department")}
          dept_field[:label] = I18n.t("ticket_fields.fields.department_msp")
        end
        render "/itil/ticket_fields/index"
      }
      format.xml { render xml: @ticket_fields.to_xml }
      format.json { render json: @ticket_fields }
    end
  end

  def update
    Rails.logger.error("Persisting asset association config failed for Account: #{Account.current.id}, Module: Ticket, Config: #{ActiveSupport::JSON.decode(params[:assetAssociationConfig])}") if params[:assetAssociationConfig].present? && !Cmdb::AssetAssociationConfigFields.persist_asset_fields_config(params[:assetAssociationConfig], :ticket)
    super
    CustomTranslate.mark_outdated!
  ensure
    DataVersion::Account.reset_field_versions(account_id: current_account.id)
    clear_cache
  end

  def workspace_reorder
    super
  ensure
    DataVersion::Account.reset_field_versions(account_id: current_account.id)
    clear_cache
  end

  def enqueue_reverse_sync
    if valid_reverse_sync?
      SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, {
        table_name: 'Helpdesk::TicketField',
        module_name: 'Helpdesk::TicketField',
        deleted_record_ids: @deleted_field_ids,
        user_id: User.current.id
      })
      query_hsh = {
        account_id: Account.current.id,
        module_name: 'Helpdesk::TicketSource'
      }
      SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, {
        table_name: 'Helpdesk::TicketSource',
        module_name: 'Helpdesk::TicketSource',
        user_id: User.current.id
      }) if execute_on_sandbox_mapper(:find, query_hsh).blank?
    end
    super
  end

  private

    def module_name
     "Ticket"
    end

    def get_ticket_field_count_by_type
      @field_types_count = module_fields_count( Workspace.current.all_ticket_fields_from_cache.select { |field| !field.default? && field.workspace_id == Workspace.current.display_id }, module_name, get_section_field_count )
    end

    def get_section_field_count
      workspace = Workspace.current
      fields = workspace.ticket_fields_from_cache
      workspace.non_global_it_like_template? ? fields.select(&:has_section?).length : fields.select { |field| !field.default? }.select(&:has_section?).length
    end

    def process_meta_info(field_details)
      details = (field_details[:field_options] || {})
      details["meta"] ||= {}
      fld_value = meta_field_details(field_details, VISIBLE_IN_APPROVALS_PAGE)
      details["meta"][VISIBLE_IN_APPROVALS_PAGE] = (DEFAULT_SR_APPROVERS_FIELD.include?(field_details[:field_type]) ? true : meta_field_value(fld_value) )
      field_details[:field_options] = details
    end

    def meta_field_details(fld_details, meta_key)
      fld_details.delete(meta_key.to_sym)
    end

    def meta_field_value(value)
      [true, false].include?(value) ? value : false
    end

    def process_attach_ci_option
      ci_fields = ActiveSupport::JSON.decode params["cmdbJsonData"] if params["cmdbJsonData"].present?
      return unless ci_fields

      if (ci_fields["attach_ci_visible"])
        #If true => remove attach_ci_key if it already exists.
        Helpdesk::TicketField.remove_attach_ci_not_visible_key(current_account)
        if (ci_fields["portal_ci_search"])
          Helpdesk::TicketField.enable_portal_ci_search(current_account) #adding portal_ci_search redis key
        else
          Helpdesk::TicketField.disable_portal_ci_search(current_account) #removing portal_ci_search redis key
        end
      else
        #if false => add attach_ci_key to redis.
        Helpdesk::TicketField.add_attach_ci_not_visible_key(current_account)
        Helpdesk::TicketField.disable_portal_ci_search(current_account) #removing portal_ci_search redis key since cis should not be visible at all
      end
    end
end
