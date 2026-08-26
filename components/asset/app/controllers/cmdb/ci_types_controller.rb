class Cmdb::CiTypesController < Admin::AdminController
  include Cmdb::CiTypesHelper
  include GlobalOnlyModuleValidationConcern

  layout nil
  layout 'application', :except => [:new]

  around_replica_for(actions: %i[index show], options: { if: :api_call? })

  before_action { |c| c.requires_feature :cmdb }
  before_action :load_ci_type, only: [:update, :destroy, :show, :disable, :enable]

  def index
    respond_to do |format|
      format.html {
        @ci_types = convert_to_tree(scoper.arrange(:order => :ref_id),true).to_json.html_safe
      }
      format.json do
          array = []
          ci_types = Cmdb::CiType.find_from_cache(:all)
          ci_types.each { |ci_type| 
            #Removing the root node, so that it conforms to JSON REST API standards
            array << ci_type.as_json['ci_type']
          }
          render :json => array
      end
    end
  end

  def show
   respond_to do |format|
    ci_type_fields = @citype.path_field_objs
      format.json do        
          array = []
          ci_type_fields.each { |ci_type| 
            #Removing the root node, so that it conforms to JSON REST API standards
            array << ci_type.as_json['ci_type_field']
          }
          render :json => array
      end
    end
  end 

  def new
  	@citype = scoper.new(:parent_id => params[:parent_id])
    @custom_root_count = @citype.custom_max_ref_id_and_count.count
    @ci_types = get_select_options_with_custom_root(scoper.visible, @custom_root_count)
    render :partial => "form"
  end

  def edit
  end

  def update
    if @citype.update(params[:cmdb_ci_type])
      render :json => { :status => true, :item_name => @citype.label }.to_json
    else
      render :json => { :status => false }.to_json
    end
  end

  def create
  	@citype = scoper.new(params[:cmdb_ci_type])
	  @citype.parent_ci_type = params[:cmdb_ci_type][:parent_id]
    if @citype.save
      flash[:notice] = t('cmdb.ci_type.create_success', :ci_type_name => @citype.label)
      redirect_to edit_cmdb_ci_type_field_path(@citype)
    else
      flash[:error] = @citype.errors.full_messages.to_sentence
      redirect_to cmdb_ci_types_path
    end
  end

  def destroy
    if @citype.destroy 
      respond_to do |format|
        format.json { render :json => {:status => true}.to_json }
        format.html { redirect_to((cmdb_ci_types_path), :notice => t('cmdb.ci_type.delete_success', :ci_type_name => @citype.label)) }
      end
    else
      respond_to do |format|
        format.json {render :json => {:status => false, :message => @citype.errors.full_messages.to_sentence }}
        format.html { redirect_to(edit_cmdb_ci_type_field_path(@citype), :notice => @citype.errors.full_messages.to_sentence) }
      end
    end
  end

  def disable
    if @citype.disable
      render :json => {:status => true, :msg => t("itil.ci_type.disable_success", :ci_type => @citype.label)}
    else
      render :json => {:status => false, :msg => @citype.errors.messages[:disable].to_sentence }
    end 
  end

  def enable
    if @citype.enable
      render :json => {:status => true, :msg => t("itil.ci_type.enable_success", :ci_type => @citype.label)} 
    else
      render :json => {:status => false, :msg => @citype.errors.messages[:enable].to_sentence }
    end 
  end

  private

  def scoper
    current_account.ci_types
  end

  def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    fields = %i(label description)
    fields |= [:parent_id] if action_name.eql?('create')
    fields
  end

  def permit_cname
    :cmdb_ci_type
  end

  def load_ci_type
    @citype = (@action == :update) ? scoper.visible.find(params[:id]) : scoper.find(params[:id])
  end

end