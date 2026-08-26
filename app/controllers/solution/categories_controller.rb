# encoding: utf-8
class Solution::CategoriesController < ApplicationController
  
  before_action :render_404, unless: -> { api_call? || is_native_mobile? }
  before_action :set_native_mobile, only: :index
  before_action :load_category, only: [:update, :destroy, :show]

  def index
    categories = current_portal.solution_categories

    respond_to do |format|
      format.json { render json: categories.includes(:folders).to_json(except: [:account_id, :import_id], include: folder_scope) }
      format.nmobile { render json: categories.map(&:to_mob_json_index) }
    end
  end

  def show
    render json: @category.to_json(except: [:account_id, :import_id],
        include: folder_scope)
  end

  def create
    category = current_account.solution_categories.new(params[nscname])
    
    if category.save
      render json: category, status: :created, location: category
    else
      render json: category.errors, status: :unprocessable_entity
    end
  end

  def update
    if @category.update(params[nscname])
      render json: @category, status: :ok, location: @category
    else
      render json: @category.errors, status: :unprocessable_entity
    end
  end

  def destroy
    @category.destroy unless @category.is_default?

    head :ok
  end

  private

    def nscname
      @nscname ||= controller_path.gsub('/', '_').singularize
    end

    def allowed_permit_action?
      [:create, :update].include?(action_name.to_sym)
    end

    def accessible_permit_keys
      %i(name description)
    end

    def folder_scope
      { :folders => { :except => [:account_id,:import_id] }}
    end

    def portal_scoper
      current_portal.solution_categories
    end

    def load_category
      @category = portal_scoper.find_by!(id: params[:id])
    end

end
