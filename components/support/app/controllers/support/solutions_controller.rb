class Support::SolutionsController < SupportController
  before_action :set_native_mobile, only: :index
  before_action :load_category, only: [:show]
  before_action { |c| c.check_portal_scope :open_solutions }

  def index
    respond_to do |format|
      format.html {
        load_agent_actions("/a/solutions/", :view_solutions)
        set_portal_page :solution_home 
      }
      format.json {
        load_customer_categories
        render :json => @categories.to_json(:include=>:public_folders)
      }
      format.nmobile {
        load_customer_categories
        render :json => @categories.map(&:to_mob_json_index)
      }
    end
  end

  def show
    respond_to do |format|
      format.html {
        load_agent_actions("/a/solutions/categories/#{@category.id}", :view_solutions)
        load_page_meta
        set_portal_page :solution_category 
      }
    end
  end

  private

  def load_category
    @category = current_portal.accessible_solution_categories.from_portal_workspaces.find_by(id: params[:id])
    (raise ActiveRecord::RecordNotFound and return) if @category.nil?
  end

  def load_customer_categories
    solution_categories = @current_portal.accessible_solution_categories.from_portal_workspaces
    @categories = solution_categories.customer_categories.includes(:public_folders)
  end

  def load_page_meta
    @page_meta ||= {
      title: @category.translated_name,
      description: @category.translated_description,
      canonical: support_solution_url(@category, host: current_portal.host)
    }
  end
end