class Cmdb::RelationshipTypesController < Admin::AdminController
  include HelpdeskControllerMethods
  include GlobalOnlyModuleValidationConcern

   # layout nil
   layout 'application'

  def new
    respond_to do |format|
      format.js{
        render layout: false 
      }
    end
  end

  before_action { |c| c.requires_feature :cmdb }

  def index
    @items = scoper
  end

  def list
    @relationships = scoper
    if api_call?
      render json: @relationships.map { |relationship| relationship.as_json['relationship_type'] }
    else
      render :json => {:success => true, :content => render_to_string(:partial => "cmdb/relationship_types/list_relationships")}
    end
  end

  def destroy
    item = @items.first
    respond_to do |format|
      if item.destroy
        format.js{
          flash[:notice] = I18n.t('relationship.success_drop')
          after_destroy_js
        }
      else
        format.js{
          render(:update) { |page| 
            flash[:notice] = item.errors.full_messages.to_sentence
            show_ajax_flash(page)
          }
        }
      end
    end
  end

  def edit_error
    render :json => { :errors => @item.errors }
  end

  def edit
    respond_to do |format|
      format.js{
        render layout: false 
      }
    end
  end

  def load_item
    @item = scoper.find_by(id: params[:id])
    @item || raise(ActiveRecord::RecordNotFound)
  end

  private

    def permissible(workspace_id, permissible_workspace_ids)
      return super unless [ :list ].include?(action)
      return permissible_workspace_ids.present?
    end

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      [:forward_relationship, :backward_relationship, :description, :downstream_impact, :upstream_impact]
    end

  protected
    def scoper
      current_account.relationship_types
    end
end
