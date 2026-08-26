class Cmdb::ContractTypeFieldsController < Admin::AdminController

  include GlobalOnlyModuleValidationConcern

  before_action { |c| c.requires_feature :contract }
  	
	inherits_custom_fields_controller

  before_action :load_contract_type, only: [:update]
  before_action :load_item, only: [:edit]
  before_action :load_fields, only: [:new, :edit]

  def new
    render 'edit'
  end

	def update
    redirect_to cmdb_contract_types_path, :notice => @contract_type.errors.full_messages.to_sentence and return if @contract_type.errors.any?
  	super
    current_account.clear_contract_type_fields_cache @contract_type
  	if @errors.empty?
        notice_msg = params[:new_form] ? "cmdb.contract_type.create_notification" : "cmdb.contract_type.update_notification"
    		redirect_to cmdb_contract_types_path, :notice => t(notice_msg, :contract_type => @contract_type.name)
  	else
        redirect_to edit_cmdb_contract_type_field_path(@contract_type.contract_type_id)
  	end
	end

	private
    # To be used by custom-fields gem.
    def scoper_class
      @contract_type.fields
    end

    def contract_type_scoper
    	current_account.cmdb_contract_types
  	end

    def permit_cname
      :cmdb_contract_type
    end

    def allowed_permit_action?
      action_name.eql?('update')
    end

    def accessible_permit_keys
      %i(name description approval_required)
    end

    def load_contract_type
      if params[:new_form]
        @contract_type = contract_type_scoper.build(params[:cmdb_contract_type])
        @contract_type.save
      else
        load_item
        @contract_type.attributes = params[:cmdb_contract_type]
        @contract_type.save if @contract_type.changed?
      end
      @contract_type
    end

    def load_item
      @contract_type = contract_type_scoper.find_by(contract_type_id: params[:id].to_i ) || raise(ActiveRecord::RecordNotFound)
    end

    def load_fields
      @contract_type ||= contract_type_scoper.new
      @fields_to_render = index_scoper
      @fields_json = fields_as_json @fields_to_render
    end

    def index_scoper
      @index_scoper ||= @contract_type.contract_fields
    end
end
