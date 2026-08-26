# frozen_string_literal: true
class Software::ApplicationInsightsController < Software::ApplicationController
  include Software::RequireFeatureChecksConcern

  around_replica_for(actions: %i[index])
  before_action :validate_params, :sanitize_params, :load_object, only: [:update]

  def index
    super
    render_view(Software::ApplicationInsightBlueprint, @items, 200, construct_options(:insights))
  end

  def update
    if @item.update(params[cname])
      render_view(Software::ApplicationInsightBlueprint, @item, 200, { view: :private_api_show, root: :application_insight })
    else
      render_errors(@item.errors)
    end
  end

  private

  def feature_name
    [ FeatureConstants::CMDB, FeatureConstants::SAAS_MANAGEMENT ] # Both feature should be there
  end

  def scoper
    Cmdb::ApplicationInsight
  end

  def software_directory_scoper
    Directory::Software
  end

  def load_objects
    case params[:type]
    when Software::ApplicationInsightConstants::INSIGHT_TYPES[:compliances]
      @insight_tag = 'user_deactivated'
      @items = compliances
    when Software::ApplicationInsightConstants::INSIGHT_TYPES[:usage]
      @items = usage_insights
    when Software::ApplicationInsightConstants::INSIGHT_TYPES[:operational]
      @insight_tag = 'no_license'
      @items = build_items(Cmdb::ApplicationInsight.operational_insights, @insight_tag)
    end
    @directory_ref_ids = @items.map { |item| item[:directory_ref_id] }.compact
    load_logos
  end

  def load_object
    @item = scoper.find_by(application_id: params[:id], type_id: params[:type_id])
    log_and_render_404 unless @item
  end

  def view_name
    private_api? ? :"private_api_#{@action}" : :"public_api_#{@action}"
  end

  def construct_options(root_name)
    options = { view: view_name, root: root_name, insight_type: params[:type], insight_tag: @insight_tag }
    options.merge!({directory_ref_id_vs_logo_url: @directory_ref_id_vs_logo_url, meta: construct_meta}) if private_api? && index?
    options
  end

  def construct_meta
    meta_hash = {}
    meta_hash[:"#{params[:type]}_count"] = @items.size
    meta_hash[:currency_symbol] = account.currency_symbol
    meta_hash.merge!({ compliances_count: compliances_count, usage_count: Cmdb::ApplicationInsight.usage_insights_apps.length }) if params[:type].eql?(Software::ApplicationInsightConstants::INSIGHT_TYPES[:operational])
    meta_hash
  end

  # Validate for Index
  def validate_filter_params
    params.permit(*Software::ApplicationInsightConstants::INDEX_FIELDS)
    @insight_filter = Software::ApplicationInsightFilterValidation.new(params)
    render_errors(@insight_filter.errors, @insight_filter.error_options) unless @insight_filter.valid?
  end

  def accessible_permit_keys
    Software::ApplicationInsightConstants::DEFAULT_FIELDS
  end

  def validate_params
    insight_filter = Software::ApplicationInsightFilterValidation.new(params)
    render_errors(insight_filter.errors, insight_filter.error_options) unless insight_filter.valid?
  end

  def sanitize_params
    params[:type_id] = Software::ApplicationInsightConcern::USAGE_INSIGHT_TYPES[params[cname].delete(:usage_type).to_sym]
  end
  # Validation - END

  def compliances
    fetched_compliance_apps = Cmdb::ApplicationInsight.compliance_apps.group('cmdb_applications.id, cmdb_applications.name, cmdb_application_categories.name, cmdb_applications.directory_ref_id')
    .select('cmdb_applications.id AS application_id', 'cmdb_applications.name AS application_name', 'cmdb_application_categories.name AS application_category', 'cmdb_applications.directory_ref_id AS directory_ref_id', 'COUNT(cmdb_application_users.user_id) AS users_count')
    .order(id: :desc)
    @apps_util_info = Cmdb::ApplicationInsight.apps_utilization(fetched_compliance_apps.map(&:application_id))
    build_items(fetched_compliance_apps, @insight_tag)
  end

  def compliances_count
    Cmdb::ApplicationInsight.compliance_apps.count('DISTINCT(cmdb_applications.id)')
  end

  # TO-DO All the insight counts are for now restricted to limit 200 for beta validation. Will be moved to pagination approach shortly.
  def usage_insights
    fetched_insights_apps = Cmdb::ApplicationInsight.usage_insights_apps
    @apps_util_info = Cmdb::ApplicationInsight.apps_utilization(fetched_insights_apps.map(&:application_id))
    build_items(fetched_insights_apps, Cmdb::ApplicationInsight::USAGE_INSIGHT_TYPES.stringify_keys.invert)
  end

  def build_items(applications, insight_type)
    applications.each_with_object([]) do |application, app_array|
      app_hash = {
        application_id: application[:application_id],
        application_name: application[:application_name],
        application_category: application[:application_category],
        insight_type: insight_type.is_a?(Hash) ? insight_type[application[:type_id]] : insight_type,
        directory_ref_id: application[:directory_ref_id]
      }
      app_hash.merge!(cost_saving_hash(application)) unless params[:type].eql? 'operational'
      app_array.push(app_hash)
    end
  end

  def cost_saving_hash(application)
    {
      user_count: application[:user_count],
      potential_savings: Cmdb::ApplicationInsight.app_cost_savings(@apps_util_info, application[:application_id], application[:user_count]),
      billing_cycle: @apps_util_info[application[:application_id]].try(:[], :is_unlimited) ? nil : @apps_util_info[application[:application_id]].try(:[], :billing_cycle)
    }
  end

  def load_logos
    @directory_ref_id_vs_logo_url = [] and return if @directory_ref_ids.blank?
    @directory_ref_id_vs_logo_url = software_directory_scoper
      .where(id: @directory_ref_ids)
      .each_with_object({}) { |app, hash| hash[app.id] = app.cdn_logo_url }
  end
end
