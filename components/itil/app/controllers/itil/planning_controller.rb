class Itil::PlanningController < ApplicationController
  include HelpdeskControllerMethods
  include Itil::Permissions
  include Itil::ItilControllerMethods
  include CloudFilesHelper
  include Itil::FreezeChangePlanning
  include BusinessRules::ExecControllerMethods

  before_action do |c|
    c.requires_feature :itil_modules
  end
  skip_before_action :load_item
  before_action :load_plan
  before_action :set_native_mobile, :verify_itil_edit_permission, only: [:update_analysis, :delete_analysis]
  before_action :verify_change_freeze, only: [:update_analysis, :delete_analysis]

  PLANNING_TYPE_VALUES = [:problem_cause, :problem_impact, :problem_symptom, :change_reason, 
    :change_impact, :change_plan, :backout_plan, :build_plan, :test_plan]

  def update_analysis
    type, mod_name = params[:type], params["itil_#{params[:mod]}".to_sym]
    raise "Type not included in PLANNING_TYPE_VALUES list" and return unless validate_field?(type)
    if params[:mod].eql?("changes")
      update_change_analysis(type, mod_name)
    else
      @obj = @item.safe_send(type) || @item.safe_send("build_#{type}")
      update_object(type, mod_name)
    end
  end

  def delete_analysis
    type = params[:type].to_sym
    if(validate_field?(params[:type]) && @item.safe_send(type).destroy)
      respond_to do |format|
        format.js {
          render :partial => "itil/shared/analysis/delete_analysis", :locals => {
            :mod => params[:mod],
            :type => params[:type],
            item: @item.reload,
            analysis_field: @item.is_a?(Itil::Change) ? { type => nil } : nil,
          }
        }
        format.nmobile {
          render json: { success: true }
        }
      end
    else
      respond_to do |format|
        format.js { render(:update) { |page| page<< "load = jQuery('.loading-box:visible'); load.hide(); load.siblings().show();" } }
        format.nmobile {
          render json: { success: false }
        }
      end
    end
  end

  def edit_analysis
    render :partial => "itil/shared/analysis/edit_analysis", :locals => {
      :value => @item,
      :mod => params[:mod],
      :type => params[:type],
      :destination => itil_update_analysis_path(:mod => params[:mod],:id => @item.display_id), :type_title => I18n.t("itil.#{params[:mod].singularize}.types.#{params[:type]}")
    }
  end

  private

  def permit_cname
    params[:type]
  end

  def allowed_permit_action?
    action_name.eql?('update_analysis')
  end

  def accessible_permit_keys
    %i(description description_html)
  end

  def validate_field?(type)
    (!params[:mod].eql?("changes") && PLANNING_TYPE_VALUES.include?(type.to_sym)) ||
        (params[:mod].eql?("changes") && current_account.change_planning_fields_from_cache.map(&:name).include?(type))
  end

    def load_plan
    itil_module = params[:mod].to_sym
    @item = send("permissible_#{itil_module}").find_by_param(params[:id], current_account)
    @item || handle_responses(send("itil_#{itil_module}_url"))
  end

  def update_js_response(message = nil)
    type = params[:type]
    render :partial => "itil/shared/analysis/update_analysis", :locals => {
                      :type => type,
                      :mod => params[:mod],
                      :value => @item,
                      analysis_field: @item.is_a?(Itil::Change) ? { type => @obj&.description } : nil,
                      :type_title => I18n.t("itil.#{params[:mod].singularize}.types.#{type}"),
                      :delete_analysis => itil_delete_analysis_path(:type => type, :mod => params[:mod], :id => params[:id]),
                      :message => message
    }
  end

  def handle_response(message)
    respond_to do |format|
      format.nmobile {
        render :json => {:message => message } }
      format.js {
        action = params[:action]
        if "update_analysis".eql?(action)
          update_js_response(message)
        else
          render(:update) do |page|
            flash[:notice] = message
            show_ajax_flash(page)
            page << "load = jQuery('.loading-box:visible'); load.hide(); load.siblings().show();"
            page << "jQuery('html, body').animate({ scrollTop: 0 }, 'slow');"
          end
        end
      }
    end
    return
  end

  def update_object(type, mod_name)
    @obj.account_id ||= current_account.id
    @obj.user_id ||= current_user.id if @obj.respond_to?(:user_id)
    params[type][:attachments] = mod_name[:attachments] if mod_name && mod_name[:attachments]
    associate_attachments(@obj, params)
    build_attachments @obj, type.to_sym
    render_update_response
  end

  def update_change_analysis(type, mod_name)
    field = current_account.change_planning_fields_from_cache.detect { |f| f.name.eql?(type) }
    if field.cust_field?
      @obj = @item.safe_send(type) || @item.build_planning_details(field.id)
    else
      @obj = @item.safe_send(type) || @item.safe_send("build_#{type}")
    end
    update_object(type, mod_name)
  end

  protected

  def render_update_response
    type = params[:type]
    if @obj.update(params[type.to_sym].delete_if { |k, _v| :attachments.to_s.eql?(k.to_s) })
      render_success_response
    else
      render_error_response
    end
  end

  def render_success_response
    @item.reload
    respond_to do |format|
      format.html do
        redirect_to @item
      end
      format.js do
        update_js_response
      end
      format.nmobile do
        render json: @obj.to_mob_json.merge!(success: true)
      end
    end
  end

  def verify_itil_edit_permission
    itil_module = params[:mod].to_sym
    handle_responses(send("itil_#{itil_module}_url")) unless current_user.privilege?("edit_#{itil_module}".to_sym, @item, options: { workspace_id: @item.workspace_id} )
  end

  def render_error_response
    type = params[:type]
    respond_to do |format|
      format.html do
        redirect_to @item
      end
      format.js do
        flash[:error] = @obj.errors.full_messages[0]
        if @item.class.name.eql?('Itil::Change'.freeze) and @obj.errors.messages.keys.first.eql?(:"attachments.base")
          flash[:error] = I18n.t('itil.changes.invalid_attachment')
        end
        render template: "itil/notes/error", locals: { redactor_type: type }
      end
      format.nmobile { render json: {success: false} }
    end
  end
end
