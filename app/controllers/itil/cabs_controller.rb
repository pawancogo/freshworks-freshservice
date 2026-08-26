class Itil::CabsController < GroupsController

  before_action { |c| c.requires_feature :itil_modules }

  include HelpdeskControllerMethods
  include ExportCsvUtil
  include GlobalOnlyModuleValidationConcern
  include GettingStarted::AccountOnboardingConcern

  skip_before_action :load_item, :validate_ws
  skip_before_action :build_agent_groups_attributes, :build_disable_approval, :build_delete_rest_group_approval
  alias :load_cab :load_item
  before_action :load_cab, only: [:show, :edit, :update, :destroy, :detach_user]
  before_action :set_native_mobile, only: :index
  before_action :set_date_filter , only: [:export]
  after_action :save_onboarding_progress, only: [:create], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service

  def index
    @items = scoper
    respond_to do |format|
      format.nmobile {
        render json: { itil_cabs: @items.map(&:to_mob_json_index) }
      }
      format.html 
    end
  end

  def show
    redirect_to :action => 'edit'
  end

  def edit
  end

  def detach_user
    @item.detach_user(params[:user_id])
    head :ok
  end

  def configure_export
    csv_headers = Itil::ItilModelExtension.cab_csv_headers
    render partial: 'itil/cabs/configure_export', locals: {csv_headers: csv_headers}
  end

  def export
    last_cab_export = current_user.data_exports.of_type(:cab).last
    trans_key = (last_cab_export.blank? || last_cab_export.status == DataExport::EXPORT_STATUS[:completed] || !last_cab_export.last_error.blank?) ? 'info' : 'already_running'
    SidekiqWorker.enqueue(::Export::Base, params) if trans_key == 'info'
    flash[:info] = t("export_data.cab_export.#{trans_key}")
    redirect_to itil_cabs_path
  end

  private

  def process_item
    @item.populate_agents params[:AgentGroups]
  end

  def after_destroy_url
    itil_cabs_path
  end

  def scoper
    current_account.cabs
  end

  def nscname
    @nscname ||= "itil_cab"
  end

  def permit_cname
    :itil_cab
  end

  def item_url
    itil_cabs_path
  end

end
