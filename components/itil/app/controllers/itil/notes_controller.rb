class Itil::NotesController < ApplicationController

  before_action :load_params, if: :check_for_params
  before_action :load_parent
	
  include HelpdeskControllerMethods
	include ParserUtil
  include Itil::Permissions

  skip_before_action :build_item
  skip_before_action :load_item
	alias :build_note :build_item
  alias :load_note :load_item

  before_action { |c| c.requires_feature :itil_modules }
  before_action :validate_emails, only: [:create, :update]
  before_action :build_note, only: [:create]
  before_action :load_note, only: [:show, :edit, :update, :destroy]
  before_action :verify_permission, only: [:create, :show, :edit, :update, :destroy]
  before_action :load_attachments, only: [:update]
  before_action :set_native_mobile, only: [:create, :edit, :update, :destroy, :index]

  def create_error
    respond_to do |format|
      format.html { render :action => :new }
      format.xml  { render :xml => @item.errors }
      format.js { 
        flash[:error] = @item.errors.full_messages[0]
        render template: "itil/notes/error", locals: { redactor_type: :note }
      } #Added for ITIL
      format.widget { 
        flash[:error] = "Error in creating the ticket. Try again later."
        render :action=>:create_ticket_status, :layout => "widgets/contacts"
      }
      format.all {# TODO-RAILS3 
        render body: " ", status: :not_acceptable
      }
      format.json {
        render :json => { :status => false, :errors => @item.errors }.to_json #Added for ITIL
      }
    end
  end

  def edit_error
    respond_to do |format|
      format.js { render(:update) { |page| page<< "jQuery('.edit_note_form_container').find(':submit').enable().val(\"#{I18n.t("update")}\");" } }
    end
  end

  def destroy
    @item.update(:deleted => 1)
    respond_to do |format|
      format.js {
        flash[:notice] = I18n.t(:"flash.general.#{params[:action]}.success", :human_name => controller_name.singularize)
      }
      format.nmobile {
        render json: {success: true}
      }
    end
  end

  def edit
    respond_to do |format|
      format.nmobile {
        render json: @item.to_mob_json
      }
    end
  end

  def index
    respond_to do |format|
      format.nmobile {
        render json: {itil_notes: scoper.visible.includes(:attachments, :user, :cloud_files).map(&:to_mob_json)}
      }
    end
  end

  def item_url
    @parent
  end

  protected

  	def scoper
  		@parent.notes
  	end

    def load_params
      mod = params[:problem_id] ? "Itil::Problem" : (params[:change_id] ? "Itil::Change" : (params[:release_id] ? "Itil::Release" : nil ))
      raise "Error :: Invalid value passed for the parent id" unless mod
      params[:parent_type] = mod
      params[:parent_id] = params["#{params[:parent_type].demodulize.downcase}_id".to_sym]
    end

    def check_for_params
      params[:parent_type].blank? && params[:parent_id].blank? 
    end

  	def load_parent
    	@parent = current_account.send(parent_type).find_by(display_id: params[:parent_id])
  	end

  	def parent_type
    	return "itil_changes" if params[:parent_type] == "Itil::Change"
    	params[:parent_type].demodulize.downcase.pluralize
    end

  private

  def allowed_permit_action?
    [:create, :update].include?(action_name.to_sym)
  end

  def accessible_permit_keys
    [:body, :body_html, :private, to_emails: [], cc_emails: []]
  end

  	def validate_emails
  		params[:itil_note][:to_emails] = fetch_valid_emails(params[:itil_note][:to_emails]) if params[:itil_note][:to_emails]
  		params[:itil_note][:cc_emails] = fetch_valid_emails(
  			params[:itil_note][:cc_emails]) if params[:itil_note][:cc_emails]
  	end

    def load_attachments
      build_attachments @item, :itil_note
      params[:itil_note].delete_if{|k,v| :attachments.to_s.eql?(k.to_s)}
    end 

    def post_persist
      respond_to do |format|
        format.nmobile {
          render json: @item.to_mob_json.merge!(success: true)
        }
        format.any {
          super
        }
      end
    end

  def verify_permission
    mod = params[:parent_type].demodulize.downcase
    if [:edit, :show].include?(action)
      verify_itil_permission(@parent, mod)
    else
      handle_responses(send("itil_#{mod}s_url")) unless verify_note_edit_permission(mod)
    end
  end

  # If user has view_mod priv can add private note in pcr.
  # If user has create_mod priv can add public/private note in pcr.
  # If user has edit_mod priv can create/update/delete note in pcr.
  def verify_note_edit_permission(mod)
    return true if User.current.privilege?("edit_#{mod}s".to_sym, @parent)
    return can_create_note?(mod) if action == :create
    false
  end

  def can_create_note?(mod)
    return true if User.current.privilege?("create_#{mod}s".to_sym, @parent)
    has_view_privilege = User.current.privilege?("view_#{mod}s".to_sym, @parent)
    return has_view_privilege if params['itil_note']['private'].nil?
    if mod == 'change'
      params['itil_note']['private'].to_s.to_bool && has_view_privilege
    else
      has_view_privilege
    end
  end
end