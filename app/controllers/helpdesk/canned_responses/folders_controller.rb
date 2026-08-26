# encoding: utf-8
class Helpdesk::CannedResponses::FoldersController < ApplicationController

  include Itil::RouteHelper
  include EsmAuthorization

  before_action :set_current_workspace, :check_user_workspace
  before_action :load_object, only: [:update, :edit, :show, :destroy]
  before_action :check_default, only: [:edit, :destroy, :update]
  before_action :load_folders, :new_folder, only: [:index, :show]
  before_action :set_selected_tab

  def index
    case params[:tab]
    when 'shared'
      @current_folder = @gfolder
    else
      @current_folder = @pfolder
    end
    @ca_responses   = visible_responses(@current_folder) if @current_folder
    render :index
  end

  def show
    @ca_responses = visible_responses(@current_folder)
    respond_to do |format|
      format.html {
        render :index
      }
      format.js
    end
  end

  def new
    @current_folder = scoper.new
    respond_to do |format|
      format.html {
        if request.xhr?
          render :layout => false
        else
          redirect_to resource_locator('folders', :index)
        end
      }
      format.xml  { render :xml => @current_folder }
    end
  end

  def create
    @current_folder = scoper.build(params[:admin_canned_responses_folder])
    respond_to do |format|
      if @current_folder.save
        format.html {
          redirect_to(resource_locator('folder', :index, id: @current_folder),
                      :notice => t('canned_folders.folder_created'))
        }
        format.xml  { render :xml => @current_folder,
                      :status => :created,
                      :location => @current_folder }
      else
        format.html { render :action => "new" }
        format.xml  { render :xml => @current_folder.errors,
                      :status => :unprocessable_entity }
      end
    end
  end

  def edit
    respond_to do |format|
      format.html  # edit.html.erb
      format.xml  { render :xml => @current_folder }
    end
  end

  def update
    respond_to do |format|
      if @current_folder.update(params[:admin_canned_responses_folder])
        format.html {
          redirect_to(resource_locator('folder', :index, id: @current_folder) ,
                      :notice => t('canned_folders.updated'))
        }
        format.xml  { head :ok }
      else
        format.html {
          redirect_to(resource_locator('folder', :index, id: @current_folder),
            notice: @current_folder.errors.full_messages.to_sentence)
        }
      end
    end
  end

  def destroy
    flash[:notice] = t('canned_folders.deleted') if @current_folder.destroy

    respond_to do |format|
      format.html do
        redirect_to(resource_locator('folders', :index), notice: t('canned_folders.deleted'))
      end
      format.js {
        render :update do |page|
          page.redirect_to resource_locator('folders', :index)
        end
      }
      format.xml  { head :ok }
    end
  end

  private

  def permit_cname
    cname
  end

  def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    [:name]
  end
  def load_object
    @current_folder = scoper.find(params[:id])
  end    

  def check_default
    if @current_folder.is_default?
      raise t('canned_folders.no_edit')
    end
  end    

  def load_folders
    scoper.default_folder.each do |folder|
      @pfolder = folder if folder.personal?
      @gfolder = folder if folder.general?
    end
    if privilege?(:manage_canned_responses)
      @ca_res_folders = scoper.all
    else
      @ca_res_folders = [@pfolder]
    end
  end

  def visible_responses(folder)
    if privilege?(:manage_canned_responses) and !folder.personal?
      folder.canned_responses
    else
      folder.canned_responses.only_me(current_user)
    end
  end

  def new_folder
    @new_ca_res_folder = scoper.new
  end

  def cname
    @cname ||= 'admin_canned_responses_folder'
  end  

  def scoper
    Workspace.current.canned_response_folders
  end

  def check_user_workspace
    access_denied unless esm_allowed? && WorkspaceStrategies::Helpers::CannedResponse.fetch(:workspace_accessible?, @current_workspace)
  end

  def set_selected_tab
    @selected_tab = privilege?(:view_admin) ? :admin : :settings
  end  
end
