# frozen_string_literal: true
class EmployeeOnboarding::BaseController < ApiApplicationController
  include Admin::EmployeeOnboardingHelper
  skip_before_action :load_object

  before_action  :validate_params, only: [:toggle, :initiator_groups]
  after_action :data_will_change, only: [:toggle, :initiator_groups]
  before_action :filter_params, only: [:approvals], if: :edit_approval?

  def about
    @json_response = {active: scoper.active, actors: scoper.actors_from_cache(true), groups: get_groups(current_account.onboarding_groups_from_cache), waiting_requests: onboarding_request.all_waiting.any? }.to_json
    success_response
  end

  def toggle
    if scoper.update_active(parse_params[:active])
      @json_response = {active: scoper.active }.to_json
      success_response
    else
      render_custom_errors(scoper)
    end
  end

  def initiator_groups
    update_eob_group
    if scoper.update_columns(form_data: scoper.form_data)
      scoper.clear_eob_groups
      @json_response = get_groups(current_account.onboarding_groups_from_cache).to_json
      success_response(response_code: :created)
      else
        @json_response = scoper.errors.to_json
        error_response
    end
  end

  def approvals
    begin
      if edit_approval?
        scoper.form_data[:approvals] = ParamsHelper.mark_unsafe(params: params[cname])
        @json_response, response = scoper.update_columns(form_data: scoper.form_data) ? [{approvals: scoper.form_data[:approvals]}.to_json, 'success_response'] : [scoper.errors.to_json, 'error_response']
      else
        @json_response, response = {approvals: scoper.form_data[:approvals]}.to_json, 'success_response'
      end
      send("#{response}")
    rescue Exception
      render_request_error(:opertion_failure, 500)
    end
  end

  def catalog_items
    load_items
    @json_response = {items: @item_details || [], total_pages: @items.try(:total_pages) }.to_json
    success_response
  end

  def catalog_item_fields
    item = current_account.catalog_items.find(params[:id])
    @json_response = {item_fields: get_ci_custom_fields_data(item)}.to_json
    success_response
  end

  private

  def parse_params # include json params bhooshiek
    @eob__base_params ||= {'action': params[:action]}.with_indifferent_access.tap do |eob_param|
      BASE_INPUT_FIELDS.each do |elem|
       next if params.dig(cname, elem).nil?
        eob_param[elem] = params[cname][elem]
       end
    end
  end

  def validate_params # name change should be affected
    base_params = EmployeeOnboarding::BaseValidation.new(parse_params)
    render_custom_errors(base_params, true) unless base_params.valid?
  end

  def update_eob_group
    scoper.form_data[:groups] = {'agent' => parse_params[:agent] || [], 'requester' => parse_params[:requester] || [] }
   end

  def filter_params
    params_to_permit = [fields: [:reporting_manager, :department]]
    params_to_permit << :auto_approve if params[:auto_approve].nil?
    params_to_permit << {auto_approve:[:reporting_manager, :department]} unless params[:auto_approve].nil?
    params[cname] = params[cname].permit(params_to_permit)
    params[cname].require(:fields).permit(:reporting_manager, :department)
  end

  def edit_approval?
    request.put?
  end

  def get_groups(emp_groups)
    groups = { groups: [], requester_groups: [] }
    emp_groups.each do |mod, ids|
      mod_name = (mod == 'agent') ? :groups : :requester_groups
      groups[mod_name] += current_account.safe_send("#{mod_name}").where(id: ids).pluck(:id, :name).each_with_object([]) { |arr, res| res.push({ id: arr[0], value: arr[1] }) }
    end
    groups
  end
end
