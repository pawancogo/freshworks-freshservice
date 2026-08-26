class Contract::ContractExporter < Export::Exporter
	include Cmdb::ContractsHelper
  include CustomFields::Constants
  include FormatDates
  include DateTimeFormatter

  def form_headers
    #@default_fields has the default feilds for all contracts belonging to contract, contract type and contract renewal
    @default_fields = Itil::ItilModelExtension.send("#{@export_type}_csv_headers")
    @default_fields.reject! { |df| df[:value] == 'workspace' } if Workspace.single_workspace_mode

    default_headers = @default_fields.dup
    @unique_custom_fields = []
    @custom_fields  = get_all_custom_fields 
    @fields_map = form_fields_map_and_unique_custom_fields
    all_headers = get_all_headers(default_headers)
  end   

  def get_all_custom_fields
    Cmdb::ContractTypeField.select('name,label,contract_type_id,field_type').where('deleted'=>false)
  end

	def batch_process
    contract_filter = export_params[:contract_filter]
    contract_data_hash = export_params[:contract_filter_hash]
    contract_filter = (["active","expired","all"].include? contract_filter)?contract_filter:"all"
    params = {}
    @contracts = get_contracts(contract_filter, contract_data_hash)
	  add_to_records(@contracts)		
  end 

	def get_fields_key
		fields_key = [] 
		@default_fields.each do |field| 
			fields_key<<"#{field[:value]}" 
		end
		fields_key
	end

	def export_data(records=[])
	    @no_export_data = true
	    @records = records
	    batch_process
	    @records
	end

	def add_to_records(contracts)
		if contracts.length > 0
			@no_export_data = false
			contracts.find_each do |contract|
  			begin
  	  	c = []
  			@default_fields.each do |field|
          if ["start_date", "end_date"].include? field[:value]
            c<<formated_date(get_data(contract,field[:value]),{:format => :short_day_separated, :include_year => true})
          elsif field[:value].eql? "status"
            c<<Contract::ContractConstants.status_names.key(get_data(contract,field[:value]))
          elsif field[:value].eql? "license_type"
  				  c<<Contract::ContractConstants.license_type_names[get_data(contract,field[:value])]
          else
            c<<escape_html(strip_formula_injection(get_data(contract,field[:value])))
          end
  			end
        @unique_custom_fields.each do |unique_field|
          field_name = @fields_map["#{contract.type.id}_#{unique_field[:name]}_#{unique_field[:label]}"]
          if field_name.present?  
            if unique_field[:field_type].eql? CUSTOM_FIELD_PROPS[:custom_date][:type] 
              c<<formated_date(get_custom_data(contract,field_name),{:format => :short_day_separated, :include_year => true})
            else
              c<<escape_html(strip_formula_injection(get_custom_data(contract,field_name)))
            end
          else
            c<<nil
          end
        end
        @records << c
        rescue => e
            NewRelic::Agent.notice_error(e,{:custom_params => {:description => "Error occoured while exporting Contract #{contract.id} for account #{@current_account.id}"}})
        end
			end
		end
	end

  def get_data(contract,key)
    case key
    when "approver"
      value = contract.current_data.try(:approver).try(:email)
    when "requester"
      value = contract.requester.email
    when "renewal_status"
      value = contract.try(:current_renewal).try(:status_name)  
    else
      value = contract.send(key)
    end
    return (key.eql? "to_emails" and value.present?) ? value.join(",").to_s : value.is_a?(ActiveRecord::Base) ? value.name : value
  end

  def get_custom_data(contract,field_name)
    value = contract.current_data.custom_field[field_name]
    return value
  end

  def form_fields_map_and_unique_custom_fields
    #fields_map has contract_id,field_name,field_label as key and field_name as value 
    #since combination of contract_id, field_name,field_label is unique for each field even if the field names are duplicated while editing
    fields_map = {}
    name_label_map = {}
    @custom_fields.each do |field|
      fields_map["#{field.contract_type_id}_#{field.name}_#{field.label}"] = field.name
      if name_label_map[field.name].nil? || name_label_map[field.name] != field.label
        name_label_map[field.name] = field.label
        @unique_custom_fields.push(field)
      end
    end
    fields_map
  end

  def get_contracts(filter_name, data_hash)
    contract_scoper = @current_account.cmdb_contracts.joins(:renewals).permissible(@current_user)
    sql_conditions = Cmdb::Filters::CustomContractFilter.new('Cmdb::Contract').deserialize_from_params({filter_name: filter_name, data_hash: data_hash}).sql_conditions
    additional_join = 'left join cmdb_contract_type_field_data on cmdb_contract_type_field_data.contract_renewal_id = cmdb_contract_renewals.id and cmdb_contract_type_field_data.account_id = cmdb_contract_renewals.account_id' if sql_conditions[0].include?(Contract::ContractConstants::CUSTOM_FIELD_DATA_TABLE)
    contract_scoper.joins(additional_join).where(sql_conditions).includes(:vendor, :type, :current_data, :current_renewal, current_data: :approver).order('created_at DESC')
  end

  def get_all_headers(default_headers)
    labels = []
    default_headers.each do |default_header| 
      labels<<"#{default_header[:label]}"
    end
    @unique_custom_fields.each do |custom_header| 
      labels<<"#{custom_header.label}"
    end
    labels
  end
end
