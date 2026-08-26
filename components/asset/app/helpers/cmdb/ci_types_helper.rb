module Cmdb::CiTypesHelper
	
	include Itil::ItilHelperMethods
	def addNodeRecurse(arg,selected,skip_last_level,padding=0,add_links=false)
		parent = ""
		arg.each do |key|
			if(key[:metadata][:level] <4)
				parent << "<option style=padding-left:#{padding}em level='#{key[:metadata][:level]}' class='indend#{key[:metadata][:level]}' data-path='#{key[:metadata][:path_info]}' data-type='ci_type'"
				parent << " selected='selected' " if selected && key[:metadata][:id]==selected 
				parent << " value=#{key[:metadata][:id]}> "+key[:data]
				parent << "</option>"
			elsif skip_last_level.blank?
				parent << "<option style=padding-left:#{padding}em level='#{key[:metadata][:level]}' class='indend#{key[:metadata][:level]}' data-path='#{key[:metadata][:path_info]}' data-type='ci_type'"
				parent << " selected='selected' " if selected && key[:metadata][:id]==selected 
				parent << " value=#{key[:metadata][:id]}> "+key[:data]+"</option>" 
			end
			# if add_links
			# 	parent << addHref(key[:id])
			# end
        	parent << addNodeRecurse(key[:children],selected,skip_last_level,padding+1,false)
    	end
   		parent
	end

	def addNew
		newNodeForm = []
		newNodeForm << %(<div class='newNode'>)
		newNodeForm << %(<form id='newNodeForm' action='/cmdb/ci_types' method='post'>)
		newNodeForm << %(<input type='text' name='cmdb_ci_type[label]' placeholder='#{I18n.t('cmdb.ci_type.name')}' />)
		newNodeForm << %(<input type='text' name='cmdb_ci_type[description]' placeholder='#{I18n.t('cmdb.ci_type.short_desc')}' />)
		newNodeForm << %(<input type='hidden' id='parent_id' name='cmdb_ci_type[parent_id]' value=''/>)
		newNodeForm << %(</form>)
		newNodeForm << %(<div class='pull-right'>)
		newNodeForm << %(<button class='btn' onclick='fnRemove(event, this)'>#{I18n.t('cmdb.ci_type.cancel')}</button>)
		newNodeForm << %(<button class='btn btn-primary left_margin' onclick='fnSubmit()'>#{I18n.t('cmdb.ci_type.next')}</button>)
		newNodeForm << %(</div>)
		newNodeForm << %(<div class='clear'></div>)
		newNodeForm << %(</div>)
		newNodeForm << %(<div class='clear'></div>)
		newNodeForm.join.html_safe
	end

	def add_link(citype,add_new_link,href="")
		enableOrDisableIcon = !citype.disabled ? 'ficon-disable-new' : 'ficon-enable-new';
		enableOrDisableToolTip = !citype.disabled ? I18n.t('cmdb.ci_type.disable') : I18n.t('cmdb.ci_type.enable');
		href << "<div class='links-container'>"
	    href << "<a class='add-link ficon-add-new tooltip #{(citype.disabled ? 'hide' : '')}' onclick='fnAddlink(event, this, #{citype.id})' title='#{I18n.t('cmdb.ci_type.add')}'></a>" if(citype.depth < 4 && add_new_link)
	    href << "<a class='edit-link ficon-edit tooltip #{(citype.disabled ? 'hide' : '')}' onclick='editLink(event,#{citype.id})' title='#{I18n.t('cmdb.ci_type.edit')}'></a>"
	    href << "<a class='delete-link ficon-delete tooltip' onclick='fnDeletelink(event, this, #{citype.id})' title='#{I18n.t('cmdb.ci_type.delete')}'></a>" unless citype.is_default
	    href << "<a class='enable-link tooltip #{(citype.parent ? (citype.parent.disabled ? 'hide' : enableOrDisableIcon) : enableOrDisableIcon)}' onclick='fnEnableOrDisablelink(event, this, #{citype.id})' title='#{enableOrDisableToolTip}'></a>" if citype.is_default
    	href << "</div>"
    	href
  	end

  	def get_select_options(ci_scoper,selected=nil)
  		addNodeRecurse(convert_to_tree(ci_scoper.arrange(:order => :ref_id)), selected, false).html_safe
  	end

	def get_workflow_ci_options(ci_scoper, selected = nil)
		if ::Account.current.itam_powered_from_device42?
			options_html = ""
			::Itam::Constants::WAAS_ENTITIES.each do |opt|
				options_html << "<option style=padding-left:0em level='1' class='indend1' data-path='' data-type='ci_type'"
				options_html << " selected='selected' " if selected&.to_s == opt[:id].to_s
				options_html << " value=#{opt[:id]}> #{opt[:label]}</option>"
			end
			return options_html.html_safe
		end
		addNodeRecurse(convert_to_tree(ci_scoper.arrange(order: :ref_id)), selected, false).html_safe
	end

  	def get_select_options_with_custom_root(ci_scoper, custom_root_count)
  		(custom_root_count > 4 ? "<option value=''></option>" : "<option value=''></option><option level='0' class='indend0 add-to-root' data-path='' data-type='ci_type' value='root' >\\#{I18n.t('cmdb.ci_type.root_level')}</option> ").html_safe + addNodeRecurse(convert_to_tree(ci_scoper.arrange(:order => :ref_id)), nil, true).html_safe
  	end

  	def convert_to_tree(hashArg,add_new_link=false, clsName="", path="", arrayArg=[])
		parent_cls = clsName
		parent_path = path
		hashArg.each do |key,val|
			node = parent_path.blank? ? "#{custom_escape(key.label)}" : "#{parent_path} / #{custom_escape(key.label)}"
			cls_name = (key.is_default && Cmdb::CmdbConstants::CI_TYPES.key?(key.label.downcase.parameterize.underscore.to_sym)) ? "#{parent_cls} #{CGI.escape(key.label.downcase.gsub!(/( )?/, ''))}" : parent_cls
			to_send = val.empty? ? parent_cls : cls_name
			this_node = {
				data: "<i data-name='#{CGI.escape(key.label.downcase.tr(' ', '_'))}' data-id=#{key.id} class='#{cls_name} " + (key.disabled ? 'greyed_out' : '') + "'></i><div class='citype-container " + (key.disabled ? 'greyed_out' : '') + "'>#{CGI.escapeHTML(key.label).html_safe}</div>" + ( add_link(key, add_new_link) if add_new_link ).to_s,
				:metadata => { 	:id => key.id,
								:desc => key.description,
								:level => key.depth,
								:name => key.label,
								:path_info => parent_path
							},			
				:children => convert_to_tree(val,add_new_link,to_send,node)
			}
			arrayArg << this_node
		end
		arrayArg
  	end

  def custom_escape(label)
    label.split(' ').map { |e| CGI.escape(e) }.join(' ') # this will ensure the space is not escaped as + in the UI.
  end
end
