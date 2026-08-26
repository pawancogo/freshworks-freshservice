class Support::Solutions::FoldersController < SupportController
	before_action :set_native_mobile, only: :show
	before_action :scoper, :check_folder_permission
	before_action { |c| c.check_portal_scope :open_solutions }
	
	def show
		params[:page] = params[:page].to_i if params[:page]
		@page_title = @folder.name
		respond_to do |format|
			format.html {
				load_agent_actions("/a/solutions/categories/#{@category.id}/folders/#{@folder.id}", :view_solutions)
				load_page_meta
				set_portal_page :article_list
			}
			format.json { render :json => @folder.as_json(include: Mobile::Actions::Solution::Folder::PORTAL_ARTICLE_JSON) }
			format.nmobile { render json: @folder.to_mob_json(true) }
		end
	end

	private

	# rubocop:disable Layout/IndentationConsistency, Cop/CopDisableFinder
	def scoper
		# to avoid n+1 queries for attachments thrown when hitting nmobile json
		@folder = current_account.folders.includes((is_native_mobile? || api_call?) ? { published_primary_articles: [:attachments, :cloud_files] } : {}).find_by(id: params[:id])
		(raise ActiveRecord::RecordNotFound and return) if @folder.nil?
    is_accessible_in_portal = main_portal? if !::Account.current.multiple_portals_itsm_enabled?
    is_accessible_in_portal ||= current_portal.has_solution_category?(@folder.category_id)
    wrong_portal and return unless is_accessible_in_portal
		@category = @folder.category
	end
	# rubocop:enable Layout/IndentationConsistency, Cop/CopDisableFinder

	def load_page_meta
		@page_meta ||= {
			title: @folder.name,
			description: @folder.description,
			canonical: support_solutions_folder_url(@folder, host: current_portal.host)
		}
	end

	def check_folder_permission
		return redirect_to support_solutions_path if !@folder.nil? and !@folder.visible?(current_user)
	end

end
