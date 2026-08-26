# encoding: utf-8
class Solution::ArticlesController < ApplicationController
  
  before_action :redirect_if_valid_req, unless: :api_call?

  before_action { |c| c.check_portal_scope :open_solutions }
  before_action :load_article, only: [:show, :update, :destroy]
  before_action :check_folder_permission
  before_action :check_deactive_agent?, only: [:create, :update], if: :api_call?

  def show
    render json: @article
  end

  def create
    @article = @current_folder.articles.new(params[nscname])
    set_item_user

    set_solution_tags
    if @article.save
      render json: @article, status: :created, location: @article
    else
      render json: @article.errors, status: :unprocessable_entity
    end
  end

  def update
    set_solution_tags
    if @article.update(params[nscname])
      render json: @article, status: :ok, location: @article
    else
      render json: @article.errors, status: :unprocessable_entity
    end
  end

  def destroy
    @article.destroy

    head :ok
  end

  protected

    def load_article
      @article = current_account.solution_articles.find(params[:id])
    end

    def nscname
      @nscname ||= controller_path.gsub('/', '_').singularize
    end

    def set_item_user
      @article.user ||= current_user if (@article.respond_to?('user=') && !@article.user_id)
      @article.account ||= current_account
    end

    def set_solution_tags      
      return unless params[:tags] && (ParamsHelper.hash_like?(params[:tags]) && params[:tags][:name].present?)
      @article.tags.clear
      tags = params[:tags][:name]
      ar_tags = tags.split(',').map(&:strip).uniq    
      new_tag = nil

      ar_tags.each do |tag|      
        new_tag = Helpdesk::Tag.find_by(name: tag, account_id: current_account) ||
           Helpdesk::Tag.new(:name => tag ,:account_id => current_account.id)
        begin
          @article.tags << new_tag
        rescue ActiveRecord::RecordInvalid => e
        end

      end   
    end

  private
    def load_folder
      folder_id = params[:folder_id] || params.dig(:solution_article, :folder_id)
      @current_folder = @article ? @article.folder : (folder_id ? current_account.folders.find(folder_id) : nil)
    end

    def check_folder_permission
      load_folder
      obj = @article || @current_folder
      article_permission = obj.is_managed_by?(current_user)
      article_permission = article_permission || (action.eql?(:show) && @current_folder.visible?(current_user))

      # If @current_folder is present, check if it is visible to current user. Otherwise check if article's folder is visible to current_user
      unless article_permission
        respond_to do |format|
          format.json { access_denied }
        end
      end
    end

    # deactive agent validation
    def check_deactive_agent?
      user_id = params.dig(:solution_article,:user_id).to_i
      invalid_user = current_account.deactivated_agents_from_cache.detect { |agent| agent.user_id == user_id }
      if invalid_user.present?
        render json: { status: false, errors: t("js_translations.deactivation.active_agent_msg",name: :user) }.to_json
      end
    end

    def redirect_if_valid_req
      return redirect_to_kbase_v2 if params[:action].eql?("show")
      render_404
    end

    def redirect_to_kbase_v2
      redirect_to "/a/solutions/articles/#{params[:id].to_i}"
    end

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      %i(title description art_type folder_id status user_id)
    end

    def accessible_except_keys
      :tags
    end
end
