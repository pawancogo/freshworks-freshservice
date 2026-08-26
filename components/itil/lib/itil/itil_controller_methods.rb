module Itil::ItilControllerMethods
  extend ActiveSupport::Concern

  include Itil::ApprovalHelperMethods
  include Itil::PermissibleMethods
  include TpcrHelperMethods
  include CloudFilesHelper
  include BusinessRules::ExecControllerMethods
  include Freshrelease::SlackHelper

  included do
     around_action :custom_run_on_replica, only: [:index, :show, :print]
     before_action :build_itil_body_attributes, only: [:create, :update]
     before_action :card_view?, only: [:index]
  end

  def load_by_param(id)
    scoper.find_by_param(id, current_account)
  end

  def load_itil_items
    @items = send("permissible_#{cname}s").where(display_id: params[:ids] || params[:id])
    self.instance_variable_set("@#{cname.pluralize}", @items)
  end

  def load_itil_item
    @item ||= load_by_param(params[:id])
    instance_variable_set("@#{cname}", @item)
    handle_responses(send("itil_#{cname}s_url")) unless @item && current_user&.send("has_#{cname}_permission?", @item)
  end

  def filter_edit_privileged_param_ids
    params[:ids] = (params[:ids] || [params[:id]]).map(&:to_i)
    check_load_privilege(params[:ids], "edit_#{cname}s".to_sym)
  end

  def filter_delete_privileged_param_ids
    params[:ids] = (params[:ids] || [params[:id]]).map(&:to_i)
    check_load_privilege(params[:ids], "delete_#{cname}s".to_sym)
  end

  def check_load_privilege(ids, privilege)
    model_name = "#{(cname == 'change') ? 'itil_change' : cname}s"
    query = Workspace::PermissibleQuery::Pcr.build(current_user, cname, privilege)
    @items = current_account.safe_send(model_name).where(display_id: ids).where(query)
    params[:ids] = @items.map(&:display_id)
    instance_variable_set("@#{cname.pluralize}", @items)
    @unprivileged_ids = ids - params[:ids]
  end

  def create
    associate_attachments(@item, params)
    build_attachments @item, nscname
    if @item.save_itil_module
      post_persist
    else
      if @item.errors[:closure_rules].present?
        @closure_rules_error_msg = api_call? ? t("closure_rules.problem_errors.create_problem") : "<div class='prb-toaster'> #{t("closure_rules.problem_errors.create_problem")} </div>"
        @item.errors.delete(:closure_rules)
      end
      create_error
    end
  end

  def update
    associate_attachments(@item, params)
    build_attachments @item, nscname
    choice_id_mapping_for_api if @item.is_a?(Itil::Change) && params[:format].present?
    if @item.update_itil_module_attributes(params[nscname])
      verify_permission_after_update
      post_persist
    else
      edit_error
    end
  end

  def edit
    respond_to do |format|
      format.html { redirect_to @item }
      format.nmobile {
        render json: { "#{cname}_properties" => mobile_form_fields(false, false, true, @item.workspace&.make_current), :planning_properties => ((cname == 'change') ? plan_form_fields(false, @item.workspace) : nil) }
      }
    end
  end

  def export_activities
    SidekiqWorker.enqueue(Itil::ActivityExport, { display_id: @item.display_id,
                                                  human_display_id: @item.human_display_id,
                                                  since: (@item.created_at.to_f * 1000).to_i,
                                                  before: (Time.now.utc.to_f * 1000).to_i,
                                                  module_name: cname.to_sym
    })
    head :ok
  end

  def edit_error
    json_error_hash = { status: false, errors: @item.errors }
    if request.xhr? && @item.is_a?(Itil::Problem) && @item.errors[:closure_rules].present?
      json_error_hash[:closure_rules_errors] = construct_closure_rules_error(@item, :toastr_with_links)
    end
    respond_to do |format|
      format.html {
        if CommonConstants::ITIL_MODULES.include?(module_type.to_sym)
          flash[:error] = t(:'flash.general.update.failure', human_name: CustomTranslate.module_name_or_self(cname.humanize.downcase))
          redirect_to @item
        else
          render action: :edit
        end
      }
      format.json {
        render json: json_error_hash.to_json
      }
      format.nmobile {
        render json: { success: false, errors: @item.errors }
      }
    end
  end

  def post_persist
    respond_to do |format|
      format.nmobile {
        render json: @item.to_mob_json.merge!(success: true)
      }
      format.any {
        super
      }
    end
  end

  def detach_ci
    asset_ids = params[nscname][:asset_ids]
    respond_to do |format|
      unless asset_ids.to_a.empty?
        result = @item.destroy_associated_ci(asset_ids)
        response = result == true ? {:success => result } : {:errors => {:error => result }}
        format.json { render json: response.to_json }
      else
        format.json { render json: { errors: { error: "asset_ids are mandatory for detach_ci" } }.to_json }
      end
    end
  end

  def show
    respond_to do |format|
      format.html
      format.json { render json: @item.to_json }
      format.nmobile { render json: @item.to_mob_json }
    end
  end

  def delete_forever
    SidekiqWorker.enqueue(Workers::PcrDelete, {account_id: current_account.id, ids: params[:ids], cname: cname, current_user_id: current_user.id})
    flash[:no_fade_notice] = t("item_delete_forever", count: params[:ids].count, item_name: t("pcr.#{cname}", count: params[:ids].count) )
    redirect_to after_destroy_url
  end

  def empty_trash
    SidekiqWorker.enqueue(Workers::PcrDelete, {account_id: current_account.id, cname: cname, current_user_id: current_user.id})
    flash[:no_fade_notice] = t("item_delete_forever.empty_trash", item_name: t("pcr.#{cname}.other"))
    redirect_to after_destroy_url
  end

  def build_itil_body_attributes
    module_name = nscname.split("_").second
    if params[nscname.to_sym][:description] || params[nscname.to_sym][:description_html]
        unless params[nscname.to_sym].has_key?("#{module_name}_body_attributes".to_sym)
          itil_body_hash = permit_hash({ "#{module_name}_body_attributes".to_sym => { description: params[nscname.to_sym][:description],
                                  description_html: params[nscname.to_sym][:description_html] } })
          params[nscname.to_sym].merge!(itil_body_hash).tap do |t|
            t.delete(:description)
            t.delete(:description_html)
          end
        end
      end
  end

   def item_url
      @item
   end

   def load_notes
      @itil_notes = @item.conversation(params[:page], 30, [:user, :attachments, :cloud_files])
   end

   def notes_tab?
      params[:tab_type].eql?("notes")
  end

  def tasks_tab?
    params[:tab_type].eql?('tasks')
  end

  def assign_to_agent
    render :partial => "assign_agent"
  end

  def show_content
   if notes_tab? and (params[:page].to_i > 1)
      render :partial => 'itil/shared/notes/note', :collection => @itil_notes , :locals => {:notable_object => @item, :parent => @item}
    else
      # tab_type param value can be incidents/notes/tasks
      render :partial => "itil/shared/tabs/view_#{params[:tab_type]}"
    end
  end

  def load_user_view_perference
    @user_itil_ui_preference ||= TicketConstants::DEFAULT_VIEW_PREFERENCE
  end

  def card_view?
    @card_view ||= (is_native_mobile? || api_call? || load_user_view_perference.eql?(TicketConstants::CARD_VIEW))
  end

  def itil_current_filter
    view_context.current_filter
  end

  # load_freshrelease_modals serves the partial for freshrelease association side modals
  def load_freshrelease_modals
    init_slack_channel_list
    partials = {
                  project: "itil/shared/freshrelease_v2_project_link_modal",
                  task: "itil/shared/freshrelease_v2_item_link_modal"
                }
    render partial: partials[params[:entity].to_sym],
      locals: {
                modal_id: "link_fr_#{params[:entity]}_#{params[:location]}",
                module_name: @item.class.name.eql?('Helpdesk::Ticket') ? @item.ticket_type : @item.class.name.demodulize,
                current_user_email: current_user.email,
                is_new_page: false,
                is_existing_page: false,
                current_user_fr_pm_access: current_user.fr_pm_access
              }
  end

  def move_workspace
    @items.each do |item|
      validate_business_rules :agent, :edit_form, params, nscname, item, false, nil, {render: false, current_action: action_name.to_sym } if item.is_a?(Itil::Change)
      item.assign_attributes(params[nscname])
      @unprivileged_ids << item.display_id && next if item.errors[:business_rules].present?
      @unprivileged_ids << item.display_id unless item.save(validate: false)
    end
    respond_to do |format|
      format.json do
        response = @unprivileged_ids.present? ? { status: false, errors: @unprivileged_ids } : { status: true }
        render json: response.to_json
      end
    end
  end

  private

    def custom_run_on_replica
      if api_call? || params[:action].eql?("print")
        run_on_replica { yield }
      else
        yield
      end
    end

  def verify_permission_after_update
    if (request.xhr? && current_user && !current_user.send("has_#{cname}_permission?", @item))
      flash[:notice] = t("flash.general.access_denied")
      params[:redirect_to] = "true"
    end
  end

  def verfiy_access_permission(action = params[:action])
    type = action.split('_').last
    render body: t("flash.general.access_denied") and return unless current_user.privilege?("view_#{type.pluralize}".to_sym)
  end

  def assign_itil_items user
      failed_items = []
      agent_groups = user.groups.where(agent_groups: { observer: false }).pluck(:id)
      @items.each do |item|
        validate_business_rules(:agent, :edit_form, {owner_id: user.id}, nil, item, false, nil, {render: false} ) if item.is_a?(Itil::Change)
        if (item.group_id.nil? || agent_groups.include?(item.group_id)) && item.errors[:business_rules].blank?
          item.update(owner_id: user.id)
        else
          failed_items << item.display_id
        end
      end
      failed_items
  end

  def set_task_parent_mod
    module_name = "#{@item.class.name.demodulize.downcase}_task".to_sym
    @parent_mod = FormService::Constants::FORM_MODULES[module_name]
  end

  def accessible_workspace
    return if params.dig(nscname, :workspace_id).blank?
    type = params[:action].eql?('update') ? 'edit' : 'create'
    accessible_ws = User.current.user_workspaces("#{type}_#{cname}s".to_sym)
    return access_denied if accessible_ws.pluck(:display_id).exclude?(params.dig(nscname, :workspace_id).to_i) && !(params[:action].eql?('apply_workspace') && params.dig(nscname, :workspace_id).to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID))
  end

  def assign_multiple_error_response(failed_items)
    errors_arr = []
    errors_arr << assign_multiple_error_hash(@unprivileged_ids, 'access_denied') if @unprivileged_ids.present?
    errors_arr << assign_multiple_error_hash(failed_items, 'violated_agent_groups_items') if failed_items.present?
    errors_arr
  end

  def assign_multiple_error_hash(items, error_code)
    { ids: items, code: error_code, message: ErrorConstants::ERROR_MESSAGES[error_code.to_sym] }
  end
end
